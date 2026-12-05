"""Weighing the companion: the levers move the mass as they should."""

import json
import subprocess
import sys
from pathlib import Path

import numpy as np
import pytest

from companion_mass import weigh
from gaia_io import read_catalogue

ROOT = Path(__file__).resolve().parents[1]
RESULTS = ROOT / "results"


@pytest.fixture(scope="module")
def fit_and_row():
    fit = json.loads((RESULTS / "baseline/orbit_fit.json").read_text())
    return {k: np.array(v) for k, v in fit["draws"].items()}, read_catalogue(RESULTS / "star_catalogue.csv")


def test_calibration_adds_the_bias(fit_and_row):
    draws, row = fit_and_row
    cal = weigh(draws, row, "sed", "calibrated")["parallax_mas"]
    raw = weigh(draws, row, "sed", "uncalibrated")["parallax_mas"]
    assert np.allclose(cal - raw, -row["tentative_parallax_bias"])


def test_dr4_route_gives_dr4s_mass(fit_and_row):
    draws, row = fit_and_row
    m2 = weigh(draws, row, "sed", "orbital")["m2_msun"]
    assert 33 < np.median(m2) < 41   # DR4's black-hole catalogue: 37.4 +- 1.7


def test_levers_move_the_mass_the_right_way(fit_and_row):
    draws, row = fit_and_row
    med = lambda pm, d: np.median(weigh(draws, row, pm, d)["m2_msun"])
    assert med("sed", "uncalibrated") > med("sed", "calibrated")   # a farther star, a bigger orbit
    assert med("gsp_phot", "orbital") > med("sed", "orbital")      # a heavier star, a heavier companion


def run(out, pm="sed", d="orbital"):
    return subprocess.run([sys.executable, str(ROOT / "src/companion_mass.py"),
                           "--fit", str(RESULTS / "baseline/orbit_fit.json"),
                           "--catalogue", str(RESULTS / "star_catalogue.csv"),
                           "--primary-mass", pm, "--distance", d, "--out", str(out)],
                          capture_output=True, text=True)


def test_cli_is_deterministic(tmp_path):
    assert run(tmp_path / "a.json").returncode == 0
    assert run(tmp_path / "b.json").returncode == 0
    assert (tmp_path / "a.json").read_bytes() == (tmp_path / "b.json").read_bytes()


def test_cli_refuses_an_unknown_option(tmp_path):
    result = run(tmp_path / "c.json", d="photometric")
    assert result.returncode == 2
