"""Plot the samples in the first two learned features."""

import argparse

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--features", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    features = np.load(args.features)
    fig, ax = plt.subplots(figsize=(4, 4))
    ax.scatter(features[:, 0], features[:, 1], s=8)
    ax.set_xlabel("feature 1")
    ax.set_ylabel("feature 2")
    fig.tight_layout()
    fig.savefig(args.out, format="png", dpi=120)


if __name__ == "__main__":
    main()
