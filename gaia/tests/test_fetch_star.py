"""Which star, and which request: no network."""

from pathlib import Path

import gaia_archive
from fetch_star import first_candidate, request, star_position

ROOT = Path(__file__).resolve().parents[1]


def test_takes_the_heaviest_candidate(tmp_path):
    table = tmp_path / "candidates.csv"
    table.write_text("rank,source_id,m2\n1,4144158418573343744,48.49\n2,4318465066420528000,32.63\n")
    assert first_candidate(table) == "4144158418573343744"


def test_reads_the_position_from_the_catalogue(tmp_path):
    row = tmp_path / "catalogue.csv"
    row.write_text("source_id,ra,dec\n4144158418573343744,270.8212617422,-17.4751221488\n")
    assert star_position(row) == ("270.8212617422", "-17.4751221488")


def test_catalogue_request_names_the_star():
    url, data = request("catalogue", "4144158418573343744", gaia_archive)
    assert url == "https://gea.esac.esa.int/tap-server/tap/sync"
    assert "WHERE g.source_id = 4144158418573343744" in data["QUERY"]
    assert data["FORMAT"] == "csv"


def test_positions_request_is_dr4_epoch_astrometry():
    url, data = request("positions", "4144158418573343744", gaia_archive)
    assert url == "https://gea.esac.esa.int/data-server/data"
    assert data == {"RETRIEVAL_TYPE": "EPOCH_ASTROMETRY", "ID": "Gaia DR4 4144158418573343744",
                    "RELEASE": "Gaia DR4", "DATA_STRUCTURE": "DATAMODEL_STANDARD", "FORMAT": "csv"}


def test_windows_come_as_votable():
    _, data = request("windows", "4144158418573343744", gaia_archive)
    assert (data["RETRIEVAL_TYPE"], data["FORMAT"]) == ("EPOCH_IMAGE", "votable")


def test_black_holes_request_asks_for_the_confirmed_ones():
    from fetch_black_holes import request as bh_request
    url, data = bh_request(gaia_archive)
    assert url == "https://gea.esac.esa.int/tap-server/tap/sync"
    assert "FROM gaiadr4.bh_two_body_orbit" in data["QUERY"]
    assert "confidence_level = 1" in data["QUERY"]
