# A sub-analysis: the same options as the flake's analysis, in a file of its
# own. Its data and its seed are bound by the analysis that declares it.
{
  description = "Learn a low-dimensional representation of the measurements.";

  environment = pkgs: [
    (pkgs.python3.withPackages (ps: [
      ps.numpy
      ps.scikit-learn
      ps.matplotlib
    ]))
  ];

  data.measurements.description = "Four measurements per sample after a header line, as scikit-learn's iris.csv.";

  decisions = {
    method = {
      description = "How the features are learned.";
      rationale = "A linear projection and a non-linear encoder are both reasonable for four measurements.";
      options = {
        pca.description = "Principal component analysis";
        mlp_encoder.description = "The hidden layer of a small MLP autoencoder";
      };
    };
    n_components = {
      description = "How many features.";
      options = {
        two = { };
        three = { };
      };
    };
    random_seed.options = {
      seed_42 = { };
      seed_7 = { };
    };
  };

  outputs = {
    features = {
      type = "data";
      format = "npy";
      inputs.measurements = "measurements";
      decisions = [
        "method"
        "n_components"
        "random_seed"
      ];
      command =
        { inputs, decisions, ... }:
        "python ${./src/extract.py} --data ${inputs.measurements} --method ${decisions.method} --components ${decisions.n_components} --seed ${decisions.random_seed} --out $out";
    };

    feature_plot = {
      type = "figure";
      format = "png";
      inputs.features = "features";
      command = { inputs, ... }: "python ${./src/plot.py} --features ${inputs.features} --out $out";
    };
  };
}
