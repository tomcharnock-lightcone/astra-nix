# The feature extraction's decisions. Its seed is the analysis's, given to it
# by the analysis that uses it.
{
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
  };
}
