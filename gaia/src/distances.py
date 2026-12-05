"""The star's three distances, and how far apart they are.

Usage:
    python src/distances.py --fit results/baseline/orbit_fit.json \
        --catalogue results/star_catalogue.csv --out distances.json

From the fit's draws: Gaia's parallax as fitted (uncalibrated), the same corrected by Gaia's
tentative bias for this star (calibrated), and the parallax the orbit itself implies
(orbital). How far each of the first two is from the orbit's is measured draw by draw,
as the median difference over its spread, in sigma, so the fit's correlations count.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np

from gaia_io import read_catalogue


def summary(x: np.ndarray) -> dict[str, float]:
    p16, p50, p84 = np.percentile(x, [16, 50, 84])
    return {"median": round(float(p50), 4), "p16": round(float(p16), 4), "p84": round(float(p84), 4)}


def parallaxes(draws: dict, row: dict) -> dict[str, np.ndarray]:
    return {
        "uncalibrated": draws["plx_mas"],
        "calibrated": draws["plx_mas"] - row["tentative_parallax_bias"],
        "orbital": draws["plx_orbital_mas"],
    }


def tension(a: np.ndarray, b: np.ndarray) -> float:
    """How far a is from b, in sigma, from paired draws."""
    diff = a - b
    return float(np.median(diff) / np.std(diff))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--fit", type=Path, required=True)
    parser.add_argument("--catalogue", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    draws = {k: np.array(v) for k, v in json.loads(args.fit.read_text())["draws"].items()}
    plx = parallaxes(draws, read_catalogue(args.catalogue))
    out = {
        "parallax_mas": {k: summary(v) for k, v in plx.items()},
        "distance_kpc": {k: summary(1 / v) for k, v in plx.items()},
        "tension_sigma": {
            "uncalibrated_vs_orbital": round(tension(plx["uncalibrated"], plx["orbital"]), 2),
            "calibrated_vs_orbital": round(tension(plx["calibrated"], plx["orbital"]), 2),
        },
    }
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(out, sort_keys=True, indent=2) + "\n")


if __name__ == "__main__":
    main()
