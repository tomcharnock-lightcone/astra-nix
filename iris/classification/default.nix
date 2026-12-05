# Train a classifier on the training set and score it on the test set, from
# features (one row per sample, as a .npy array) and a split (training and
# test indices, and every sample's species, as JSON).
{
  pkgs,
  universe,
  features,
  split,
}:
let
  python = pkgs.python3.withPackages (ps: [
    ps.numpy
    ps.scikit-learn
  ]);
in
rec {
  predictions = pkgs.runCommand "predictions.csv" {
    nativeBuildInputs = [ python ];
    meta = {
      description = "The test set's predicted and true species";
      astra.type = "table";
    };
  } "python ${./src/classify.py} --features ${features} --split ${split} --classifier ${universe.classifier} --out $out";

  accuracy = pkgs.runCommand "accuracy.json" {
    nativeBuildInputs = [ python ];
    meta = {
      description = "The share of the test set classified correctly";
      astra.type = "metric";
    };
  } "python ${./src/evaluate.py} --predictions ${predictions} --out $out";
}
