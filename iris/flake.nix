{
  description = "Classify Iris flowers from learned features, under two specifications";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/319e4cebef10cbb636c6ea392137b52ad105336a";
    astra.url = "path:../astra";
    astra.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    inputs:
    inputs.astra.lib.mkFlake { inherit inputs; } {
      description = "Classify Iris flowers from learned features, under two specifications.";

      # Every recipe's PATH, from the pinned nixpkgs. The stages bring their own.
      environment = pkgs: [
        (pkgs.python3.withPackages (ps: [
          ps.numpy
          ps.scikit-learn
        ]))
      ];

      data.measurements = {
        source = ./data/iris.csv;
        description = "Fisher's Iris measurements, as scikit-learn ships them.";
      };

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

      # The two stages, each in its own file. Their data, and the
      # extraction's seed, are bound here.
      analyses = {
        feature_extraction = {
          imports = [ ./feature_extraction ];
          data.measurements.from = "measurements";
          decisions.random_seed.from = "random_seed";
        };
        classification = {
          imports = [ ./classification ];
          data.features.from = "feature_extraction.features";
          data.split.from = "split";
        };
      };

      outputs = {
        split = {
          type = "data";
          format = "json";
          description = "Training and test indices, stratified by species.";
          inputs.measurements = "measurements";
          decisions = [
            "test_split"
            "random_seed"
          ];
          command =
            { inputs, decisions, ... }:
            "python ${./src/split.py} --data ${inputs.measurements} --test ${decisions.test_split} --seed ${decisions.random_seed} --out $out";
        };

        summary = {
          type = "report";
          format = "md";
          inputs.accuracy = "classification.accuracy";
          command =
            { inputs, ... }: "python ${./src/summary.py} --accuracy ${inputs.accuracy} --out $out";
        };

        # One result: everything it reads is pinned.
        comparison = {
          type = "metric";
          format = "json";
          description = "Both specifications' accuracies, and their difference.";
          inputs = {
            a = "classification.accuracy#baseline";
            b = "classification.accuracy#mlp_svm";
          };
          command =
            { inputs, ... }: "python ${./src/compare.py} --a ${inputs.a} --b ${inputs.b} --out $out";
        };
      };

      universes = {
        baseline.decisions = {
          test_split = "twenty_pct";
          random_seed = "seed_42";
          "feature_extraction.method" = "pca";
          "feature_extraction.n_components" = "two";
          "classification.classifier" = "logistic";
        };
        mlp_svm = {
          derivedFrom = "baseline";
          decisions = {
            "feature_extraction.method" = "mlp_encoder";
            "classification.classifier" = "svm";
          };
        };
      };

      findings.specifications_agree = {
        claim = "The MLP-encoder and SVM specification classifies as well as the PCA and logistic baseline.";
        evidence = [
          { artifact = "comparison"; }
          { artifact = "classification.accuracy#baseline"; }
        ];
      };
    };
}
