"""Table: the star's fitted orbit, one parameter per row.

Usage:
    python src/table_orbit.py --fit results/baseline/orbit_fit.json --out orbit_parameters.csv

Each row gives the median of the fit's draws, the bounds of its 1σ range (the draws' 16th
and 84th percentiles, as -1σ and +1σ), and the range's half-width as a percentage of the
median.
"""

from __future__ import annotations

import argparse
import csv
import json
from pathlib import Path

import numpy as np

ROWS = [  # (parameter, unit, description, draw key, scale)
    ("period", "d", "orbital period", "P_yr", 365.25),
    ("eccentricity", "", "eccentricity", "e", 1.0),
    ("a0", "mas", "semi-major axis of the star's orbit on the sky", "a0_mas", 1.0),
    ("inclination", "deg", "inclination of the orbit", "inc_deg", 1.0),
    ("K", "km/s", "semi-amplitude of the star's radial velocity", "K_kms", 1.0),
    ("parallax", "mas", "Gaia's parallax, as fitted", "plx_mas", 1.0),
    ("parallax_orbital", "mas", "the parallax the orbit itself gives", "plx_orbital_mas", 1.0),
]


def rows(draws: dict) -> list[dict]:
    out = []
    for name, unit, description, key, scale in ROWS:
        x = np.asarray(draws[key]) * scale
        p16, p50, p84 = np.percentile(x, [16, 50, 84])
        out.append({"parameter": name, "unit": unit, "description": description,
                    "median": f"{p50:.4g}", "-1σ": f"{p16:.4g}", "+1σ": f"{p84:.4g}",
                    "half_width_pct": f"{100 * (p84 - p16) / 2 / abs(p50):.3g}"})
    return out


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--fit", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    table = rows(json.loads(args.fit.read_text())["draws"])
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with open(args.out, "w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=list(table[0]), lineterminator="\n")
        writer.writeheader()
        writer.writerows(table)


if __name__ == "__main__":
    main()
