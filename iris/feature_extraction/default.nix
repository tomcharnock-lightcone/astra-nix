# Learn a low-dimensional representation of the measurements: four per
# sample after a header line, as scikit-learn's iris.csv.
{
  pkgs,
  universe,
  measurements,
  random_seed,
}:
let
  python = pkgs.python3.withPackages (ps: [
    ps.numpy
    ps.scikit-learn
    ps.matplotlib
  ]);
in
rec {
  features = pkgs.runCommand "features.npy" {
    nativeBuildInputs = [ python ];
    meta = {
      description = "One row of learned features per sample";
      astra.type = "data";
    };
  } "python ${./src/extract.py} --data ${measurements} --method ${universe.method} --components ${universe.n_components} --seed ${random_seed} --out $out";

  feature_plot = pkgs.runCommand "feature_plot.png" {
    nativeBuildInputs = [ python ];
    meta = {
      description = "The samples in the first two features";
      astra.type = "figure";
    };
  } ''
    export HOME=$TMPDIR  # matplotlib writes its cache there
    python ${./src/plot.py} --features ${features} --out $out
  '';
}
