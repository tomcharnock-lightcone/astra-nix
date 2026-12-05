"""Split the Iris sample into training and test sets, stratified by species.

Writes the indices of each set and every sample's species, as JSON.
"""

import argparse
import json
from pathlib import Path

import numpy as np
from sklearn.model_selection import train_test_split

TEST_SIZE = {"twenty_pct": 0.2, "thirty_pct": 0.3}
SEED = {"seed_42": 42, "seed_7": 7}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data", required=True)
    parser.add_argument("--test", required=True, choices=TEST_SIZE)
    parser.add_argument("--seed", required=True, choices=SEED)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    # scikit-learn's iris.csv: a header line, then four measurements and the species.
    species = np.loadtxt(args.data, delimiter=",", skiprows=1, usecols=4, dtype=int)
    train, test = train_test_split(
        np.arange(len(species)),
        test_size=TEST_SIZE[args.test],
        random_state=SEED[args.seed],
        stratify=species,
    )
    split = {
        "train": sorted(train.tolist()),
        "test": sorted(test.tolist()),
        "species": species.tolist(),
    }
    Path(args.out).write_text(json.dumps(split) + "\n")


if __name__ == "__main__":
    main()
