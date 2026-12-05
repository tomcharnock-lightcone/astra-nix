"""Reading Gaia DR4's per-transit files for the star."""

from pathlib import Path

import numpy as np

from gaia_io import NS_PER_YEAR, T_REF_YR, read_catalogue, read_positions, read_velocities, read_windows

RESULTS = Path(__file__).resolve().parents[1] / "results"


def test_reads_the_positions():
    pos = read_positions(RESULTS / "star_positions.csv")
    assert len(pos.w_mas) == 435
    assert np.all(np.isfinite(pos.w_mas)) and np.all(pos.sigma_mas > 0)
    assert -3.0 < pos.t_yr.min() < pos.t_yr.max() < 2.6  # 2014.8 to 2019.8, from J2017.5
    assert len(np.unique(pos.transit)) == 50  # of 54 transits, 4 have no CCD that DR4 used


def test_skips_bad_ccds(tmp_path):
    header = open(RESULTS / "star_positions.csv").readline()
    cols = header.strip().split(",")
    row = {c: "" for c in cols}
    row.update(obs_time_bary_corr="0", parallax_factor_al="0.5", transit_id="1")
    n = 10
    row["obs_time_tcb"] = "(" + ", ".join([str(int(7.5 * NS_PER_YEAR))] * n) + ")"
    row["scan_pos_angle"] = "(" + ", ".join(["30.0"] * n) + ")"
    row["centroid_pos_al"] = "(1.0, 1.0, null, 1.0, NaN, 1.0, 1.0, 1.0, 1.0)"   # no AF9
    row["centroid_pos_error_al"] = "(0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1)"
    row["used_by_agis_al"] = "(true, true, true, true, true, true, false, true, true)"
    path = tmp_path / "positions.csv"
    path.write_text(header + ",".join(f'"{row[c]}"' if "," in row[c] else row[c] for c in cols) + "\n")
    pos = read_positions(path)
    # AF1..AF8 present; AF2 null, AF4 NaN, AF6 unused -> AF1, AF3, AF5, AF7, AF8 remain
    assert len(pos.w_mas) == 5
    assert np.allclose(pos.t_yr, 0.0)


def test_velocity_times_in_years_from_j2017_5():
    vel = read_velocities(RESULTS / "star_velocities.csv")
    assert len(vel.rv_kms) == 16
    assert abs(vel.t_yr[0] - (1716.2218383406023 / 365.25 - T_REF_YR)) < 1e-9


def test_reads_the_catalogue_row():
    row = read_catalogue(RESULTS / "star_catalogue.csv")
    assert row["source_id"] == "4144158418573343744"
    assert abs(row["tentative_parallax_bias"] - (-0.05132712727)) < 1e-9


def test_reads_gaias_own_windows():
    pos = read_positions(RESULTS / "star_positions.csv")
    windows = read_windows(RESULTS / "star_windows.vot", pos)
    assert len(windows) == 44                      # the transits with 2-D windows
    assert sum(np.isfinite(w.t_yr) for w in windows) == 43   # one transit has no used position
    for w in windows:
        assert w.samples.shape == (18, 6)          # AF1: 18 along scan, 6 across
        peak = np.unravel_index(np.argmax(w.samples), w.samples.shape)
        assert 3 <= peak[0] <= 14 and 1 <= peak[1] <= 4   # the star sits near the middle
