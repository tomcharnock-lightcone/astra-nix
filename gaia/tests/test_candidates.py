"""The search for heavy, dark companions, on the real Gaia DR4 slice."""

import subprocess
import sys
from pathlib import Path

import pytest

from select_candidates import read_binaries, select

ROOT = Path(__file__).resolve().parents[1]
BINARIES = ROOT / "search/data/gaia/binary_masses.csv"
OUR_STAR = "4144158418573343744"


@pytest.fixture(scope="module")
def candidates():
    return select(read_binaries(BINARIES), heavy=5.0, dark=0.2)


def test_finds_61_heavy_dark_companions(candidates):
    assert len(candidates) == 61


def test_every_candidate_has_a_measured_flux_ratio(candidates):
    assert all(row["fluxratio"] for row in candidates)


def test_assumed_flux_ratios_would_add_32():
    # Position-only solutions: no flux ratio, bounds recorded as 0 and 0.
    assumed = select(read_binaries(BINARIES), heavy=5.0, dark=0.2, measured=False)
    assert len(assumed) == 93
    added = [row for row in assumed if not row["fluxratio"]]
    assert len(added) == 32
    assert {(row["fluxratio_lower"], row["fluxratio_upper"]) for row in added} == {("0.0", "0.0")}


def test_every_candidate_passes_both_cuts(candidates):
    for row in candidates:
        assert float(row["m2_lower"]) > 5.0
        assert float(row["fluxratio_upper"]) < 0.2


def test_heaviest_first_and_our_star_on_top(candidates):
    masses = [float(row["m2"]) for row in candidates]
    assert masses == sorted(masses, reverse=True)
    assert candidates[0]["source_id"] == OUR_STAR


def test_stricter_darkness_loses_our_star():
    # Its flux ratio reaches 0.17 at the 84th percentile.
    stricter = select(read_binaries(BINARIES), heavy=5.0, dark=0.1)
    assert OUR_STAR not in {row["source_id"] for row in stricter}


def run_cli(out, heavy="above_5_msun", dark="below_0_2", evidence="measured_flux_ratio"):
    return subprocess.run(
        [sys.executable, str(ROOT / "search/src/select_candidates.py"), "--binaries", str(BINARIES),
         "--heavy-cut", heavy, "--dark-cut", dark, "--darkness-evidence", evidence,
         "--out", str(out)],
        capture_output=True, text=True,
    )


def test_cli_is_deterministic(tmp_path):
    assert run_cli(tmp_path / "a/c.csv").returncode == 0
    assert run_cli(tmp_path / "b/c.csv").returncode == 0
    assert (tmp_path / "a/c.csv").read_bytes() == (tmp_path / "b/c.csv").read_bytes()


def test_cli_refuses_an_unknown_option(tmp_path):
    result = run_cli(tmp_path / "c.csv", heavy="above_7_msun")
    assert result.returncode == 2
    assert "above_5_msun" in result.stderr
