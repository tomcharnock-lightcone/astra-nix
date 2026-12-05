"""Fit the star's orbit to its Gaia DR4 positions and velocities, and write the result as JSON.

Usage:
    python src/fit_orbit.py --positions results/star_positions.csv \
        --velocities results/star_velocities.csv --catalogue results/star_catalogue.csv \
        --fit-data positions_and_velocities --outliers clip_5_sigma \
        --noise inflate_per_dataset --measurements per_ccd --out fit.json

The catalogue row gives the starting period, eccentricity and time of periastron.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np

from fitting import FIT_DATA, MEASUREMENTS, NOISE, OUTLIERS, draws, fit_joint
from gaia_io import read_catalogue, read_positions, read_velocities

SEED = 20261202
N_DRAWS = 4000


def summary(x: np.ndarray) -> dict[str, float]:
    p16, p50, p84 = np.percentile(x, [16, 50, 84])
    return {"median": round(float(p50), 6), "p16": round(float(p16), 6), "p84": round(float(p84), 6)}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--positions", type=Path, required=True)
    parser.add_argument("--velocities", type=Path, required=True)
    parser.add_argument("--catalogue", type=Path, required=True)
    parser.add_argument("--fit-data", choices=sorted(FIT_DATA), default="positions_and_velocities")
    parser.add_argument("--outliers", choices=sorted(OUTLIERS), required=True)
    parser.add_argument("--noise", choices=sorted(NOISE), required=True)
    parser.add_argument("--measurements", choices=sorted(MEASUREMENTS), required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    row = read_catalogue(args.catalogue)
    fit = fit_joint(
        read_positions(args.positions), read_velocities(args.velocities),
        P0_yr=row["period"] / 365.25, e0=row["eccentricity"], tp0_yr=row["t_periastron"] / 365.25,
        outliers=args.outliers, noise=args.noise, measurements=args.measurements,
        fit_data=args.fit_data,
    )
    d = draws(fit, N_DRAWS, SEED)
    errors = np.sqrt(np.diag(fit.covariance))
    result = {
        "fit_data": args.fit_data,
        "parameters": {n: round(float(v), 6) for n, v in zip(fit.names, fit.values)},
        "errors": {n: round(float(v), 6) for n, v in zip(fit.names, errors)},
        "covariance": [[round(float(c), 12) for c in row_] for row_ in fit.covariance],
        "fit": {
            "inflation_positions": round(fit.inflation_positions, 4),
            "inflation_velocities": round(fit.inflation_velocities, 4),
            "n_clipped": fit.n_clipped, "n_positions": fit.n_positions,
            "n_velocities": fit.n_velocities,
            "chi2_positions": round(fit.chi2_positions, 3),
            "chi2_velocities": round(fit.chi2_velocities, 3),
        },
        "derived": {k: summary(v) for k, v in d.items()},
        "draws": {k: [round(float(x), 4) for x in v] for k, v in d.items()},
    }
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(result, sort_keys=True, indent=2) + "\n")


if __name__ == "__main__":
    main()
