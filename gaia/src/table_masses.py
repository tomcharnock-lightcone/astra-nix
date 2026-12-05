"""Table: the companion's mass by each route, one route per row.

Usage:
    python src/table_masses.py --distances distances.json \
        --row orbital=baseline.json --row calibrated=calibrated.json \
        --row uncalibrated=face_value.json --out masses.csv

Each --row names a route and its companion_mass result. The mass's 1σ range is given by its
bounds, -1σ and +1σ (the draws' 16th and 84th percentiles). The distance's tension with the
orbit's own is from distances.json, for the two parallax routes. The last column is the
chance, in per cent of the draws, that the companion is heavier than Gaia BH3, the heaviest
stellar black hole known in the Milky Way before DR4.
"""

from __future__ import annotations

import argparse
import csv
import json
from pathlib import Path

import numpy as np

BH3_MASS = 32.70  # M☉: Gaia BH3 (Gaia Collaboration, Panuzzo et al. 2024)


def row(route: str, m: dict, distances: dict) -> dict:
    tension = distances["tension_sigma"].get(f"{route}_vs_orbital", "")
    get = lambda key, digits: round(m[key]["median"], digits) if key in m else ""
    draws = np.array(m["draws_m2_msun"])
    return {
        "route": route,
        "parallax_mas": get("parallax_mas", 3),
        "distance_kpc": get("distance_kpc", 2),
        "m1_msun": get("m1_msun", 1),
        "m2_msun": round(m["m2_msun"]["median"], 1),
        "-1σ": round(m["m2_msun"]["p16"], 1),
        "+1σ": round(m["m2_msun"]["p84"], 1),
        "tension_sigma": "" if tension == "" else abs(tension),
        "heavier_than_bh3_pct": round(100 * float(np.mean(draws > BH3_MASS))),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--distances", type=Path, required=True)
    parser.add_argument("--row", action="append", required=True, metavar="ROUTE=PATH")
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    distances = json.loads(args.distances.read_text())
    table = []
    for item in args.row:
        route, path = item.split("=", 1)
        table.append(row(route, json.loads(Path(path).read_text()), distances))
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with open(args.out, "w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=list(table[0]), lineterminator="\n")
        writer.writeheader()
        writer.writerows(table)


if __name__ == "__main__":
    main()
