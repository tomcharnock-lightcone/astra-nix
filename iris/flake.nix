{
  description = "Classify Iris flowers from learned features, under two specifications";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/319e4cebef10cbb636c6ea392137b52ad105336a";
    astra.url = "path:../astra";
    astra.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    inputs:
    let
      lib = inputs.nixpkgs.lib;
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];

      # The analysis in one universe: plain derivations, from its selections.
      # `results` holds every universe's, for the comparison.
      analysis =
        pkgs: results: universe:
        let
          python = pkgs.python3.withPackages (ps: [
            ps.numpy
            ps.scikit-learn
          ]);
          # Fisher's Iris measurements, as scikit-learn ships them.
          measurements = ./data/iris.csv;
        in
        lib.fix (self: {
          feature_extraction = import ./feature_extraction {
            inherit pkgs measurements;
            universe = universe.feature_extraction;
            random_seed = universe.random_seed;
          };
          classification = import ./classification {
            inherit pkgs;
            universe = universe.classification;
            features = self.feature_extraction.features;
            split = self.split;
          };

          split = pkgs.runCommand "split.json" {
            nativeBuildInputs = [ python ];
            meta = {
              description = "Training and test indices, stratified by species";
              astra.type = "data";
            };
          } "python ${./src/split.py} --data ${measurements} --test ${universe.test_split} --seed ${universe.random_seed} --out $out";

          summary = pkgs.runCommand "summary.md" {
            nativeBuildInputs = [ python ];
            meta = {
              description = "The classifier's accuracy, in a sentence";
              astra.type = "report";
            };
          } "python ${./src/summary.py} --accuracy ${self.classification.accuracy} --out $out";

          # The same in every universe: it reads both specifications.
          comparison = pkgs.runCommand "comparison.json" {
            nativeBuildInputs = [ python ];
            meta = {
              description = "Both specifications' accuracies, and their difference";
              astra.type = "metric";
            };
          } "python ${./src/compare.py} --a ${results.baseline.classification.accuracy} --b ${results.mlp_svm.classification.accuracy} --out $out";
        });

      project =
        system:
        (lib.evalModules {
          specialArgs.pkgs = inputs.nixpkgs.legacyPackages.${system};
          modules = [
            inputs.astra.modules.default
            (
              { config, pkgs, ... }:
              {
                description = "Classify Iris flowers from learned features, under two specifications, and compare them.";

                decisions = {
                  test_split = {
                    description = "The share of samples held out to test the classifier.";
                    options = {
                      twenty_pct.description = "20%";
                      thirty_pct.description = "30%";
                    };
                  };
                  random_seed = {
                    description = "The seed of every random step.";
                    options = {
                      seed_42 = { };
                      seed_7 = { };
                    };
                  };
                };
                analyses.feature_extraction.imports = [ ./feature_extraction/decisions.nix ];
                analyses.classification.imports = [ ./classification/decisions.nix ];

                universes = {
                  baseline.decisions = {
                    test_split = "twenty_pct";
                    random_seed = "seed_42";
                    feature_extraction = {
                      method = "pca";
                      n_components = "two";
                    };
                    classification.classifier = "logistic";
                  };
                  mlp_svm = {
                    derivedFrom = "baseline";
                    decisions = {
                      feature_extraction.method = "mlp_encoder";
                      classification.classifier = "svm";
                    };
                  };
                };

                results = lib.mapAttrs (_: analysis pkgs config.results) config.selected;

                findings.specifications_agree = {
                  claim = "The MLP-encoder and SVM specification classifies as well as the PCA and logistic baseline.";
                  evidence = [
                    { result = config.results.baseline.comparison; }
                    { result = config.results.baseline.classification.accuracy; }
                  ];
                };
              }
            )
          ];
        }).config;
    in
    {
      legacyPackages = lib.genAttrs systems (system: (project system).results);
      checks = lib.genAttrs systems (system: (project system).checks);
    };
}
