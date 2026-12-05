"""Fetch Gaia DR4's confirmed black holes, for context: their names and masses.

Usage:
    python src/fetch_black_holes.py --archive search/src/gaia_archive.py --out dr4_black_holes.csv

The 26 binaries of gaiadr4.bh_two_body_orbit with confidence_level 1, from DR4's black-hole
catalogue (Gaia Collaboration 2026, arXiv:2612.04279).
"""

from __future__ import annotations

import argparse
import importlib.util
from pathlib import Path

QUERY = """
SELECT gaia_black_hole_name, source_id, m1, m1_lower, m1_upper, m2, m2_lower, m2_upper,
       period, period_error, parallax, phot_g_mean_mag
FROM gaiadr4.bh_two_body_orbit
WHERE confidence_level = 1
ORDER BY gaia_black_hole_candidate_id
"""


def load_archive(path: Path):
    spec = importlib.util.spec_from_file_location("gaia_archive", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def request(archive) -> tuple[str, dict[str, str]]:
    return f"{archive.TAP}/sync", {"REQUEST": "doQuery", "LANG": "ADQL", "FORMAT": "csv", "QUERY": QUERY}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    archive = load_archive(args.archive)
    url, data = request(archive)
    archive.fetch(url, args.out, data=data)


if __name__ == "__main__":
    main()
