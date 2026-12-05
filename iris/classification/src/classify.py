"""Train a classifier on the training set's features and predict the test set.

Writes one row per test sample: its index, its species and the prediction.
"""

import argparse
import csv
import json
from pathlib import Path

import numpy as np
from sklearn.linear_model import LogisticRegression
from sklearn.neighbors import KNeighborsClassifier
from sklearn.svm import SVC

CLASSIFIERS = {
    "logistic": lambda: LogisticRegression(max_iter=1000),
    "svm": lambda: SVC(),
    "knn": lambda: KNeighborsClassifier(n_neighbors=5),
}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--features", required=True)
    parser.add_argument("--split", required=True)
    parser.add_argument("--classifier", required=True, choices=CLASSIFIERS)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    features = np.load(args.features)
    split = json.loads(Path(args.split).read_text())
    species = np.array(split["species"])
    train, test = split["train"], split["test"]

    model = CLASSIFIERS[args.classifier]().fit(features[train], species[train])
    predicted = model.predict(features[test])

    with open(args.out, "w", newline="") as out:
        writer = csv.writer(out)
        writer.writerow(["index", "species", "predicted"])
        writer.writerows(zip(test, species[test].tolist(), predicted.tolist()))


if __name__ == "__main__":
    main()
