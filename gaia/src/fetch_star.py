"""Fetch one product of Gaia DR4, or a survey image, for the star the search found.

Usage:
    python src/fetch_star.py --candidates search/results/baseline/candidates.csv \
        --archive search/src/gaia_archive.py --product positions --out positions.csv
    python src/fetch_star.py --catalogue star_catalogue.csv \
        --archive search/src/gaia_archive.py --product field --out field.jpg

The star is the first row of the search's candidates: the heaviest dark companion. The
download code belongs to the search sub-analysis; `--archive` names its gaia_archive.py,
which the top analysis declares as an input by address (search.src_gaia_archive).

Products:
- catalogue: the star's rows in gaia_source, nss_two_body_orbit and nss_masses (TAP)
- positions: its individual position measurements (DataLink EPOCH_ASTROMETRY)
- velocities: its individual radial velocities (DataLink EPOCH_PARAMETERS_RVS_SINGLE)
- windows: the CCD windows Gaia sent home for it (DataLink EPOCH_IMAGE)
- field: a Pan-STARRS colour image, 0.1 degree across, centred on it (CDS hips2fits);
  this one reads the star's position from --catalogue instead of --candidates
"""

from __future__ import annotations

import argparse
import csv
import importlib.util
from pathlib import Path

CATALOGUE = """
SELECT g.source_id, g.ra, g.dec, g.l, g.b, g.parallax, g.parallax_error,
       g.tentative_parallax_bias, g.pmra, g.pmdec, g.phot_g_mean_mag, g.bp_rp,
       o.solution_type, o.period, o.period_error, o.eccentricity, o.eccentricity_error,
       o.t_periastron, o.t_periastron_error, o.semi_amplitude_primary,
       o.semi_amplitude_primary_error, o.semi_major_axis, o.semi_major_axis_error,
       o.inclination, o.inclination_error,
       m.m1, m.m1_lower, m.m1_upper, m.m2, m.m2_lower, m.m2_upper, m.combination_method
FROM gaiadr4.gaia_source AS g
JOIN gaiadr4.nss_two_body_orbit AS o ON o.source_id = g.source_id
JOIN gaiadr4.nss_masses AS m ON m.source_id = g.source_id
WHERE g.source_id = {source_id}
"""

DATALINK = {
    "positions": ("EPOCH_ASTROMETRY", "csv"),
    "velocities": ("EPOCH_PARAMETERS_RVS_SINGLE", "csv"),
    "windows": ("EPOCH_IMAGE", "votable"),
}

FIELD = {"hips": "CDS/P/PanSTARRS/DR1/color-z-zg-g", "width": "1000", "height": "1000",
         "fov": "0.1", "projection": "TAN", "coordsys": "icrs", "format": "jpg"}


def load_archive(path: Path):
    """The search's archive module, loaded from its file."""
    spec = importlib.util.spec_from_file_location("gaia_archive", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def first_candidate(path: Path) -> str:
    """The source_id of the search's first candidate, the heaviest."""
    with open(path, newline="") as f:
        return next(csv.DictReader(f))["source_id"]


def star_position(path: Path) -> tuple[str, str]:
    """The star's right ascension and declination, from its catalogue row."""
    with open(path, newline="") as f:
        row = next(csv.DictReader(f))
    return row["ra"], row["dec"]


def request(product: str, source_id: str | None, archive) -> tuple[str, dict[str, str]]:
    """The URL and parameters that fetch a product, other than the field."""
    if product == "catalogue":
        return f"{archive.TAP}/sync", {"REQUEST": "doQuery", "LANG": "ADQL", "FORMAT": "csv",
                                       "QUERY": CATALOGUE.format(source_id=int(source_id))}
    kind, fmt = DATALINK[product]
    return archive.DATALINK, {"RETRIEVAL_TYPE": kind, "ID": f"Gaia DR4 {int(source_id)}",
                              "RELEASE": "Gaia DR4", "DATA_STRUCTURE": "DATAMODEL_STANDARD",
                              "FORMAT": fmt}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--product", choices=["catalogue", *DATALINK, "field"], required=True)
    parser.add_argument("--candidates", type=Path)
    parser.add_argument("--catalogue", type=Path)
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    archive = load_archive(args.archive)

    if args.product == "field":
        if not args.catalogue:
            parser.error("--product field needs --catalogue")
        ra, dec = star_position(args.catalogue)
        query = "&".join(f"{k}={v}" for k, v in {**FIELD, "ra": ra, "dec": dec}.items())
        archive.fetch(f"{archive.HIPS2FITS}?{query}", args.out)
        return
    if not args.candidates:
        parser.error(f"--product {args.product} needs --candidates")
    url, data = request(args.product, first_candidate(args.candidates), archive)
    archive.fetch(url, args.out, data=data)


if __name__ == "__main__":
    main()
