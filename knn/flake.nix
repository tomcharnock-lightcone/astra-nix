{
  description = "Does k-NN on iris's MLP-encoder features classify as well as its baseline?";

  inputs = {
    iris.url = "path:../iris";
    # The same nixpkgs as iris: what both build is built once.
    nixpkgs.follows = "iris/nixpkgs";
    astra.follows = "iris/astra";
  };

  outputs =
    inputs:
    let
      lib = inputs.nixpkgs.lib;
      iris = inputs.iris;
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];

      # iris's two stages, run with this project's selections, on iris's
      # measurements and its baseline split.
      analysis =
        system: pkgs: universe:
        lib.fix (self: {
          features = import "${iris}/feature_extraction" {
            inherit pkgs;
            universe = universe.features;
            # The file alone, as iris has it, not a path into iris's source:
            # the same store path, so the stages iris runs aren't run again.
            measurements = builtins.path { path = "${iris}/data/iris.csv"; };
            random_seed = universe.random_seed;
          };
          classification = import "${iris}/classification" {
            inherit pkgs;
            universe = universe.classification;
            features = self.features.features;
            split = iris.legacyPackages.${system}.baseline.split;
          };

          against_baseline = pkgs.runCommand "against_baseline.json" {
            nativeBuildInputs = [ pkgs.python3 ];
            meta = {
              description = "This universe's accuracy against iris's baseline";
              astra.type = "metric";
            };
          } "python ${./src/compare.py} --a ${iris.legacyPackages.${system}.baseline.classification.accuracy} --b ${self.classification.accuracy} --out $out";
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
                description = "Classify iris's measurements with k-NN on MLP-encoder features, against iris's own baseline.";

                decisions.random_seed = {
                  description = "The seed of the feature extraction.";
                  options = {
                    seed_42 = { };
                    seed_7 = { };
                  };
                };
                analyses.features.imports = [ "${iris}/feature_extraction/decisions.nix" ];
                analyses.classification.imports = [ "${iris}/classification/decisions.nix" ];

                universes = {
                  mlp_knn.decisions = {
                    random_seed = "seed_42";
                    features = {
                      method = "mlp_encoder";
                      n_components = "two";
                    };
                    classification.classifier = "knn";
                  };
                  # iris's own mlp_svm: nothing new to build.
                  mlp_svm = {
                    derivedFrom = "mlp_knn";
                    decisions.classification.classifier = "svm";
                  };
                };

                results = lib.mapAttrs (_: analysis system pkgs) config.selected;

                findings.knn_matches_baseline = {
                  claim = "k-NN on two MLP-encoder features classifies the test set as well as iris's PCA and logistic baseline.";
                  evidence = [ { result = config.results.mlp_knn.against_baseline; } ];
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
