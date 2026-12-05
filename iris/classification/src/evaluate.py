"""Score the predictions: the fraction of the test set classified correctly."""

import argparse
import csv
import json
from pathlib import Path


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--predictions", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    with open(args.predictions, newline="") as predictions:
        rows = list(csv.DictReader(predictions))
    correct = sum(row["species"] == row["predicted"] for row in rows)
    accuracy = {"accuracy": round(correct / len(rows), 6), "correct": correct, "n_test": len(rows)}
    Path(args.out).write_text(json.dumps(accuracy, indent=2) + "\n")


if __name__ == "__main__":
    main()
