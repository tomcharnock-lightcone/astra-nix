"""Select the binaries whose unseen companion is heavy and dark, heaviest first.

Usage:
    python src/select_candidates.py --binaries data/gaia/binary_masses.csv \
        --heavy-cut above_5_msun --dark-cut below_0_2 \
        --darkness-evidence measured_flux_ratio --out candidates.csv

The cuts are the analysis's decisions `heavy_cut`, `dark_cut` and `darkness_evidence`;
their values are in cuts.py. A companion passes if its mass is above the heavy cut even
at its 16th percentile, and its flux ratio is below the dark cut even at its 84th
percentile. With `measured_flux_ratio`, the flux ratio must also have been measured: a
position-only solution has none, and Gaia records its bounds as 0 and 0.
"""

from __future__ import annotations

import argparse
import csv
from pathlib import Path

from cuts import DARK, HEAVY, MEASURED


def read_binaries(path: Path) -> list[dict[str, str]]:
    """The rows of the binary-mass slice, as text."""
    with open(path, newline="") as f:
        return list(csv.DictReader(f))


def select(
    rows: list[dict[str, str]], *, heavy: float, dark: float, measured: bool = True
) -> list[dict[str, str]]:
    """The rows that pass the cuts, by companion mass, heaviest first."""
    kept = [
        row for row in rows
        if row["m2_lower"] and float(row["m2_lower"]) > heavy
        and row["fluxratio_upper"] and float(row["fluxratio_upper"]) < dark
        and (row["fluxratio"] or not measured)
    ]
    return sorted(kept, key=lambda row: (-float(row["m2"]), row["source_id"]))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--binaries", type=Path, required=True)
    parser.add_argument("--heavy-cut", choices=sorted(HEAVY), required=True)
    parser.add_argument("--dark-cut", choices=sorted(DARK), required=True)
    parser.add_argument("--darkness-evidence", choices=sorted(MEASURED), required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    rows = read_binaries(args.binaries)
    kept = select(rows, heavy=HEAVY[args.heavy_cut], dark=DARK[args.dark_cut],
                  measured=MEASURED[args.darkness_evidence])
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with open(args.out, "w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=["rank", *rows[0].keys()], lineterminator="\n")
        writer.writeheader()
        for rank, row in enumerate(kept, start=1):
            writer.writerow({"rank": rank, **row})


if __name__ == "__main__":
    main()
