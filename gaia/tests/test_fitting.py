"""The joint fit of positions and velocities: on made-up data with a known answer, and on the star."""

import json
import subprocess
import sys
from pathlib import Path

import numpy as np
import pytest

from fitting import draws, fit_joint
from gaia_io import Positions, Velocities, read_catalogue, read_positions, read_velocities
from orbit import astrometric_design, campbell_to_thiele_innes, rv_design

ROOT = Path(__file__).resolve().parents[1]
RESULTS = ROOT / "results"
CHOICES = dict(outliers="clip_5_sigma", noise="inflate_per_dataset", measurements="per_ccd")


@pytest.fixture(scope="module")
def star():
    pos = read_positions(RESULTS / "star_positions.csv")
    vel = read_velocities(RESULTS / "star_velocities.csv")
    row = read_catalogue(RESULTS / "star_catalogue.csv")
    return pos, vel, row


def start(row):
    return dict(P0_yr=row["period"] / 365.25, e0=row["eccentricity"], tp0_yr=row["t_periastron"] / 365.25)


def test_recovers_a_made_up_orbit(star):
    pos, vel, row = star
    rng = np.random.default_rng(20261202)
    P, e, tp, a0, inc, om, Om, plx, K, gamma = 7.0, 0.48, 2.47, 4.4, 103.0, 19.0, 58.0, 0.33, 57.0, -82.0
    A, B, F, G = campbell_to_thiele_innes(a0, inc, om, Om)
    lin = np.array([2.0, 2.5, -5.6, -20.1, plx, A, B, F, G])
    w = astrometric_design(pos.t_yr, pos.theta_rad, pos.parallax_factor, P, e, tp) @ lin
    w = w + rng.normal(0, pos.sigma_mas)
    rv = rv_design(vel.t_yr, P, e, tp) @ np.array([gamma, K * np.cos(np.radians(om)), K * np.sin(np.radians(om))])
    rv = rv + rng.normal(0, vel.sigma_kms)
    fake_pos = Positions(pos.t_yr, pos.theta_rad, pos.parallax_factor, w, pos.sigma_mas, pos.transit)
    fake_vel = Velocities(vel.t_yr, rv, vel.sigma_kms)
    fit = fit_joint(fake_pos, fake_vel, **start(row), **CHOICES)
    d = draws(fit, 4000, seed=20261202)
    for name, truth in [("P_yr", P), ("e", e), ("a0_mas", a0), ("plx_mas", plx), ("K_kms", K)]:
        assert abs(np.median(d[name]) - truth) < 3 * np.std(d[name]), name


def test_fits_the_star(star):
    pos, vel, row = star
    fit = fit_joint(pos, vel, **start(row), **CHOICES)
    d = draws(fit, 4000, seed=20261202)
    assert 2400 < np.median(d["P_yr"]) * 365.25 < 2750
    assert 0.43 < np.median(d["e"]) < 0.54
    assert 52 < np.median(d["K_kms"]) < 62
    assert 0.29 < np.median(d["plx_mas"]) < 0.34


def test_per_transit_drops_ccds_before_averaging(star):
    pos, vel, row = star
    fit = fit_joint(pos, vel, **start(row), **{**CHOICES, "measurements": "per_transit"})
    assert fit.n_clipped == 2           # the two deviating CCD measurements, not their transits
    assert fit.n_positions == 50
    # CCDs of one transit share errors: averaged, they scatter more than independent ones would
    per_ccd = fit_joint(pos, vel, **start(row), **CHOICES)
    assert fit.inflation_positions > 1.3 * per_ccd.inflation_positions


def test_orbit_fit_json_is_deterministic(tmp_path):
    outs = []
    for name in ("a.json", "b.json"):
        out = tmp_path / name
        result = subprocess.run(
            [sys.executable, str(ROOT / "src/fit_orbit.py"),
             "--positions", str(RESULTS / "star_positions.csv"),
             "--velocities", str(RESULTS / "star_velocities.csv"),
             "--catalogue", str(RESULTS / "star_catalogue.csv"),
             "--outliers", "clip_5_sigma", "--noise", "inflate_per_dataset",
             "--measurements", "per_ccd", "--out", str(out)],
            capture_output=True, text=True)
        assert result.returncode == 0, result.stderr
        outs.append(out.read_bytes())
    assert outs[0] == outs[1]
    fit = json.loads(outs[0])
    assert {"parameters", "errors", "covariance", "fit", "derived", "draws"} <= set(fit)


def test_velocities_alone_give_no_orbit_on_the_sky(star):
    pos, vel, row = star
    fit = fit_joint(pos, vel, **start(row), **CHOICES, fit_data="velocities_only")
    d = draws(fit, 2000, seed=20261202)
    assert "a0_mas" not in d and "plx_mas" not in d
    assert 45 < np.median(d["K_kms"]) < 80   # 16 velocities over less than one orbit: loose
    assert fit.n_positions == 0


def test_positions_alone_give_no_velocity_amplitude(star):
    pos, vel, row = star
    fit = fit_joint(pos, vel, **start(row), **CHOICES, fit_data="positions_only")
    d = draws(fit, 2000, seed=20261202)
    assert "K_kms" not in d and "plx_orbital_mas" not in d
    assert "a0_mas" in d and fit.n_velocities == 0
