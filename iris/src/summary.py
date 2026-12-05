"""Summarise the classification's accuracy in a short Markdown report."""

import argparse
import json
from pathlib import Path


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--accuracy", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    result = json.loads(Path(args.accuracy).read_text())
    Path(args.out).write_text(
        "# Summary\n\n"
        f"Accuracy on the test set: **{result['accuracy']:.4f}** "
        f"({result['correct']} of {result['n_test']}).\n"
    )


if __name__ == "__main__":
    main()
