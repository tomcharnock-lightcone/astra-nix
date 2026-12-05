"""Figure: our orbit from Gaia's data beside DR4's black-hole catalogue, which added
ground-based radial velocities: the period, and the companion's mass.

Usage:
    python src/plot_ground_comparison.py --fit results/baseline/orbit_fit.json \
        --mass results/baseline/companion_mass.json --black-holes dr4_black_holes.csv \
        --out ground_comparison.png

Ours is the distribution of the fit's draws, with the orbit's own distance. DR4's is drawn
as a normal distribution from its value and 1-sigma range (Gaia Collaboration 2026,
arXiv:2612.04279). Gaia BH3's mass is 32.70 +- 0.82 M☉ (Gaia Collaboration, Panuzzo et
al. 2024); the pair-instability gap starts near 45 M☉ (Farmer et al. 2019).
"""

from __future__ import annotations

import argparse
import csv
import json
from pathlib import Path

import numpy as np

import style

STAR = "4144158418573343744"
BH3 = (32.70, 0.82)
GAP_EDGE = 45
GAP_COLOUR = "#d28e05"


def density(x: np.ndarray, grid: np.ndarray) -> np.ndarray:
    """A smooth density of draws on a grid (Gaussian kernel, Scott's bandwidth)."""
    bw = 1.06 * np.std(x) * len(x) ** (-1 / 5)
    d = np.exp(-0.5 * ((grid[:, None] - x[None, :]) / bw) ** 2).sum(axis=1)
    return d / d.max()


def normal(grid: np.ndarray, mean: float, sigma: float) -> np.ndarray:
    return np.exp(-0.5 * ((grid - mean) / sigma) ** 2)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--fit", type=Path, required=True)
    parser.add_argument("--mass", type=Path, required=True)
    parser.add_argument("--black-holes", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    period = np.array(json.loads(args.fit.read_text())["draws"]["P_yr"]) * 365.25
    mass = np.array(json.loads(args.mass.read_text())["draws_m2_msun"])
    with open(args.black_holes, newline="") as f:
        dr4 = next(r for r in csv.DictReader(f) if r["source_id"] == STAR)
    p_dr4, p_err = float(dr4["period"]), float(dr4["period_error"])
    m_dr4 = float(dr4["m2"])
    m_err = (float(dr4["m2_upper"]) - float(dr4["m2_lower"])) / 2

    style.apply_style()
    import matplotlib.pyplot as plt

    fig, (ax_p, ax_m) = plt.subplots(1, 2, figsize=(14, 5.2), layout="constrained")

    grid = np.linspace(1900, 3300, 800)
    ax_p.fill_between(grid, density(period, grid), color=style.ORBITAL, alpha=0.45, lw=0)
    ax_p.plot(grid, density(period, grid), color=style.ORBITAL, lw=2, label="ours: Gaia's measurements")
    fine = np.linspace(p_dr4 - 6 * p_err, p_dr4 + 6 * p_err, 200)
    ax_p.plot(np.r_[grid[0], fine, grid[-1]], np.r_[0, normal(fine, p_dr4, p_err), 0], color=style.TEXT,
              lw=2, label="DR4 black-hole catalogue:\nwith ground-based velocities")
    ax_p.set(xlabel="Orbital period (days)", yticks=[], ylim=(0, 1.45))
    ax_p.set_title("The period", loc="left")
    ax_p.legend(loc="upper left", frameon=False, fontsize=12)

    grid = np.linspace(15, 75, 800)
    ax_m.axvspan(GAP_EDGE, grid[-1], color=GAP_COLOUR, alpha=0.14, lw=0)
    ax_m.text(GAP_EDGE + 1, 1.38, "pair-instability\ngap", color=GAP_COLOUR, fontsize=12, va="top")
    ax_m.axvspan(BH3[0] - BH3[1], BH3[0] + BH3[1], color=style.MUTED, alpha=0.3, lw=0)
    ax_m.text(BH3[0] - BH3[1] - 0.5, 1.38, "Gaia BH3", color=style.MUTED, fontsize=12, ha="right", va="top")
    ax_m.fill_between(grid, density(mass, grid), color=style.ORBITAL, alpha=0.45, lw=0)
    ax_m.plot(grid, density(mass, grid), color=style.ORBITAL, lw=2)
    ax_m.plot(grid, normal(grid, m_dr4, m_err), color=style.TEXT, lw=2)
    ax_m.set(xlabel="Mass of the dark companion (M☉)", yticks=[], ylim=(0, 1.45), xlim=(grid[0], grid[-1]))
    ax_m.set_title("The companion's mass", loc="left")

    fig.suptitle("With ground-based velocities: the same orbit and mass, more precisely",
                 x=0.01, ha="left", fontsize=17, color=style.TEXT)
    style.save(fig, args.out)


if __name__ == "__main__":
    main()
