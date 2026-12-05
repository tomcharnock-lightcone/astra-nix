"""Weigh the dark companion, from the fitted orbit and two choices: the visible star's mass,
and the distance that turns the wobble's angle into a size.

Usage:
    python src/companion_mass.py --fit results/baseline/orbit_fit.json \
        --catalogue results/star_catalogue.csv --primary-mass sed --distance orbital --out mass.json

primary_mass:
- gsp_phot: the visible star's mass in Gaia DR4's binary masses (nss_masses), from GSP-Phot
- sed: 0.8 +- 0.1 solar masses, from the star's spectral energy distribution, as DR4's
  black-hole catalogue finds it (Gaia Collaboration 2026, arXiv:2612.04279, sect. 4.2)

distance:
- uncalibrated: Gaia's parallax as fitted
- calibrated: that parallax minus Gaia's tentative parallax bias for this star
- orbital: the parallax the orbit itself implies, from the velocities and the wobble

The star's orbit has size a1 = a0 / parallax (AU), and Kepler's third law gives the mass.

From velocities alone the fit gives no orbit on the sky, so no inclination and no use for
a distance: the velocities give a1 sin(i) = K P sqrt(1 - e^2) / (2 pi) directly, and taking
sin(i) = 1 gives the companion's minimum mass. From positions alone there is no orbit's own
distance, which needs the velocities.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np

from gaia_io import read_catalogue
from orbit import AU_KM, YEAR_S, companion_mass

SEED = 20261202
N_KEPT = 2000
SED_MASS = (0.8, 0.1)  # solar masses: DR4's black-hole catalogue, sect. 4.2
PRIMARY_MASS = ("gsp_phot", "sed")
DISTANCE = ("uncalibrated", "calibrated", "orbital")


def summary(x: np.ndarray) -> dict[str, float]:
    p16, p50, p84 = np.percentile(x, [16, 50, 84])
    return {"median": round(float(p50), 4), "p16": round(float(p16), 4), "p84": round(float(p84), 4)}


def primary_mass_draws(choice: str, row: dict, n: int, rng) -> np.ndarray:
    if choice == "gsp_phot":
        mean, sigma = row["m1"], (row["m1_upper"] - row["m1_lower"]) / 2
    else:
        mean, sigma = SED_MASS
    return np.clip(rng.normal(mean, sigma, n), 0.1, None)


def parallax_draws(choice: str, draws: dict, row: dict) -> np.ndarray:
    if choice == "uncalibrated":
        return draws["plx_mas"]
    if choice == "calibrated":
        return draws["plx_mas"] - row["tentative_parallax_bias"]
    return draws["plx_orbital_mas"]


def weigh(draws: dict, row: dict, primary_mass: str, distance: str, seed: int = SEED) -> dict:
    """The companion's mass and what it rests on, as draws. From velocities alone, the
    minimum mass (sin i = 1) and the minimum size of the star's orbit, with no distance."""
    rng = np.random.default_rng(seed)
    n = len(draws["P_yr"])
    m1 = primary_mass_draws(primary_mass, row, n, rng)
    if "a0_mas" not in draws:
        P, e = draws["P_yr"], draws["e"]
        a1_sini = draws["K_kms"] * P * YEAR_S * np.sqrt(1 - e**2) / (2 * np.pi) / AU_KM
        return {"m1_msun": m1, "a1_au": a1_sini, "m2_msun": companion_mass(a1_sini, P, m1)}
    if distance == "orbital" and "plx_orbital_mas" not in draws:
        raise SystemExit("the orbit's own distance needs the velocities, which this fit did not use")
    plx = parallax_draws(distance, draws, row)
    a1 = draws["a0_mas"] / plx
    return {"m1_msun": m1, "parallax_mas": plx, "distance_kpc": 1 / plx, "a1_au": a1,
            "m2_msun": companion_mass(a1, draws["P_yr"], m1)}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--fit", type=Path, required=True)
    parser.add_argument("--catalogue", type=Path, required=True)
    parser.add_argument("--primary-mass", choices=PRIMARY_MASS, required=True)
    parser.add_argument("--distance", choices=DISTANCE, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    fit = json.loads(args.fit.read_text())
    draws = {k: np.array(v) for k, v in fit["draws"].items()}
    result = weigh(draws, read_catalogue(args.catalogue), args.primary_mass, args.distance)
    kind = "mass" if "parallax_mas" in result else "minimum mass, from velocities alone"
    out = {"primary_mass": args.primary_mass, "distance": args.distance, "kind": kind,
           **{k: summary(v) for k, v in result.items()},
           "draws_m2_msun": [round(float(x), 4) for x in result["m2_msun"][:N_KEPT]]}
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(out, sort_keys=True, indent=2) + "\n")


if __name__ == "__main__":
    main()
