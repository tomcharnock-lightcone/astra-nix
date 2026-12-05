"""Learn a low-dimensional representation of the Iris measurements.

PCA, or the hidden layer of a small MLP trained to reconstruct its input (an
autoencoder). Writes one row of features per sample as a .npy array.
"""

import argparse

import numpy as np
from sklearn.decomposition import PCA
from sklearn.neural_network import MLPRegressor
from sklearn.preprocessing import StandardScaler

COMPONENTS = {"two": 2, "three": 3}
SEED = {"seed_42": 42, "seed_7": 7}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data", required=True)
    parser.add_argument("--method", required=True, choices=["pca", "mlp_encoder"])
    parser.add_argument("--components", required=True, choices=COMPONENTS)
    parser.add_argument("--seed", required=True, choices=SEED)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    measurements = np.loadtxt(args.data, delimiter=",", skiprows=1, usecols=range(4))
    x = StandardScaler().fit_transform(measurements)
    n, seed = COMPONENTS[args.components], SEED[args.seed]

    if args.method == "pca":
        features = PCA(n_components=n, random_state=seed).fit_transform(x)
    else:
        encoder = MLPRegressor(
            hidden_layer_sizes=(n,),
            activation="tanh",
            solver="lbfgs",
            max_iter=2000,
            random_state=seed,
        ).fit(x, x)
        features = np.tanh(x @ encoder.coefs_[0] + encoder.intercepts_[0])

    with open(args.out, "wb") as out:
        np.save(out, features)


if __name__ == "__main__":
    main()
