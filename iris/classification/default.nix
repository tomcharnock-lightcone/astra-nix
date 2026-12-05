# A sub-analysis: classify the test set from features and a split, both
# bound by the analysis that declares it.
{
  description = "Train a classifier on the training set and score it on the test set.";

  environment = pkgs: [
    (pkgs.python3.withPackages (ps: [
      ps.numpy
      ps.scikit-learn
    ]))
  ];

  data = {
    features.description = "One row of features per sample, as a .npy array.";
    split.description = "Training and test indices, and every sample's species, as JSON.";
  };

  decisions.classifier = {
    description = "The classifier.";
    options = {
      logistic.description = "Logistic regression";
      svm.description = "Support vector machine";
      knn.description = "k-nearest neighbours, k = 5";
    };
  };

  outputs = {
    predictions = {
      type = "table";
      format = "csv";
      inputs = {
        features = "features";
        split = "split";
      };
      decisions = [ "classifier" ];
      command =
        { inputs, decisions, ... }:
        "python ${./src/classify.py} --features ${inputs.features} --split ${inputs.split} --classifier ${decisions.classifier} --out $out";
    };

    accuracy = {
      type = "metric";
      format = "json";
      inputs.predictions = "predictions";
      command =
        { inputs, ... }: "python ${./src/evaluate.py} --predictions ${inputs.predictions} --out $out";
    };
  };
}
