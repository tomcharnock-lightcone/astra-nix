"""Fetch the starting data: Gaia DR4's binary-star masses.

Run once, by hand, with network access; its two files are committed as inputs of the
analysis, and no recipe runs this script. Usage:

    python src/fetch_binaries.py [--out-dir data/gaia]

- binary_masses.csv: every binary in gaiadr4.nss_masses whose unseen companion is
  above 1 solar mass even at its 16th percentile. That is a broad slice, so that the
  analysis's own cuts (its decisions) are made in a recipe, not here.
- binary_mass_counts.csv: all binaries with both masses, counted in bins of 0.05 dex in
  each mass, to show where the slice sits among them.
"""

from __future__ import annotations

import argparse
from pathlib import Path

from gaia_archive import tap_query

BINARY_MASSES = """
SELECT source_id, m1, m1_lower, m1_upper, m2, m2_lower, m2_upper,
       fluxratio, fluxratio_lower, fluxratio_upper, combination_method, flag
FROM gaiadr4.nss_masses
WHERE m2 IS NOT NULL AND m2_lower > 1
ORDER BY source_id
"""

BINARY_MASS_COUNTS = """
SELECT log_m1_bin, log_m2_bin, COUNT(*) AS n
FROM (
    SELECT FLOOR(20 * LOG10(m1)) AS log_m1_bin, FLOOR(20 * LOG10(m2)) AS log_m2_bin
    FROM gaiadr4.nss_masses
    WHERE m1 > 0 AND m2 > 0
) AS binned
GROUP BY log_m1_bin, log_m2_bin
ORDER BY log_m1_bin, log_m2_bin
"""


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out-dir", type=Path, default=Path("data/gaia"))
    args = parser.parse_args()
    for name, adql in [("binary_masses.csv", BINARY_MASSES), ("binary_mass_counts.csv", BINARY_MASS_COUNTS)]:
        dest = tap_query(adql, args.out_dir / name)
        rows = sum(1 for _ in dest.open()) - 1
        print(f"{dest}: {rows} rows")


if __name__ == "__main__":
    main()
