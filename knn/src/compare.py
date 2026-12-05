"""Compare the accuracy of two specifications."""

import argparse
import json
from pathlib import Path


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--a", required=True)
    parser.add_argument("--b", required=True)
    parser.add_argument("--out", required=True)
    args = parser.parse_args()

    a = json.loads(Path(args.a).read_text())["accuracy"]
    b = json.loads(Path(args.b).read_text())["accuracy"]
    comparison = {"a": a, "b": b, "b_minus_a": round(b - a, 6)}
    Path(args.out).write_text(json.dumps(comparison, indent=2) + "\n")


if __name__ == "__main__":
    main()
