{
  description = "Does k-NN on iris's MLP-encoder features classify as well as its baseline?";

  inputs = {
    iris.url = "path:../iris";
    # The same environment as iris: what both build is built once.
    nixpkgs.follows = "iris/nixpkgs";
    astra.follows = "iris/astra";
  };

  outputs =
    inputs:
    let
      iris = inputs.iris;
    in
    inputs.astra.lib.mkFlake { inherit inputs; } {
      description = "Classify iris's measurements with k-NN on MLP-encoder features, against iris's own baseline.";

      environment = pkgs: [ pkgs.python3 ];

      # Read as published: data, and results pinned to iris's universes.
      uses.iris = iris;

      # iris's stages, run here with this analysis's decisions.
      analyses = {
        features = {
          imports = [ "${iris}/feature_extraction" ];
          data.measurements.from = "iris.measurements";
        };
        classification = {
          imports = [ "${iris}/classification" ];
          data.features.from = "features.features";
          data.split.from = "iris.split#baseline";
        };
      };

      outputs.against_baseline = {
        type = "metric";
        format = "json";
        description = "This universe's accuracy against iris's baseline.";
        inputs = {
          baseline = "iris.classification.accuracy#baseline";
          here = "classification.accuracy";
        };
        command =
          { inputs, ... }: "python ${./src/compare.py} --a ${inputs.baseline} --b ${inputs.here} --out $out";
      };

      universes = {
        mlp_knn.decisions = {
          "features.method" = "mlp_encoder";
          "features.n_components" = "two";
          "features.random_seed" = "seed_42";
          "classification.classifier" = "knn";
        };
        # iris's own mlp_svm: nothing new to build.
        mlp_svm = {
          derivedFrom = "mlp_knn";
          decisions."classification.classifier" = "svm";
        };
      };

      findings.knn_matches_baseline = {
        claim = "k-NN on two MLP-encoder features classifies the test set as well as iris's PCA and logistic baseline.";
        evidence = [ { artifact = "against_baseline#mlp_knn"; } ];
      };
    };
}
