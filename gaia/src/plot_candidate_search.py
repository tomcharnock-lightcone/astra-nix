"""Figure: Gaia DR4's binaries by the masses of both stars, with the heavy, dark companions.

Usage:
    python src/plot_candidate_search.py --candidates candidates.csv \
        --counts search/data/gaia/binary_mass_counts.csv --cuts search/src/cuts.py \
        --heavy-cut above_5_msun --out search.png

The cut values belong to the search sub-analysis; `--cuts` names its cuts.py, which the
top analysis declares as an input by address (search.src_cuts), so there is one copy.
"""

from __future__ import annotations

import argparse
import csv
import importlib.util
from pathlib import Path

import numpy as np
from matplotlib.colors import LogNorm

import style

BIN = 0.05  # dex: the counts file's bins (log_m_bin = floor(20 log10 m))


def read_counts(path: Path):
    """The binned counts as a 2-D array over log M1 (columns) and log M2 (rows)."""
    with open(path, newline="") as f:
        rows = [(int(float(r["log_m1_bin"])), int(float(r["log_m2_bin"])), int(r["n"]))
                for r in csv.DictReader(f)]
    i1 = np.array([r[0] for r in rows])
    i2 = np.array([r[1] for r in rows])
    n = np.array([r[2] for r in rows])
    grid = np.zeros((i2.max() - i2.min() + 1, i1.max() - i1.min() + 1))
    grid[i2 - i2.min(), i1 - i1.min()] = n
    edges1 = 10 ** (np.arange(i1.min(), i1.max() + 2) * BIN)
    edges2 = 10 ** (np.arange(i2.min(), i2.max() + 2) * BIN)
    return edges1, edges2, np.ma.masked_equal(grid, 0), int(n.sum())


def load_cuts(path: Path):
    """The search's cuts module, loaded from its file."""
    spec = importlib.util.spec_from_file_location("cuts", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--candidates", type=Path, required=True)
    parser.add_argument("--counts", type=Path, required=True)
    parser.add_argument("--cuts", type=Path, required=True)
    parser.add_argument("--heavy-cut", required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    heavy = load_cuts(args.cuts).HEAVY
    if args.heavy_cut not in heavy:
        parser.error(f"--heavy-cut must be one of {', '.join(sorted(heavy))}")

    with open(args.candidates, newline="") as f:
        cands = list(csv.DictReader(f))
    m1 = np.array([float(c["m1"]) for c in cands])
    m2 = np.array([float(c["m2"]) for c in cands])
    lo = np.array([float(c["m2_lower"]) for c in cands])
    hi = np.array([float(c["m2_upper"]) for c in cands])
    edges1, edges2, grid, total = read_counts(args.counts)

    style.apply_style()
    import matplotlib.pyplot as plt

    fig, ax = plt.subplots(figsize=(12, 7.5), layout="constrained")
    mesh = ax.pcolormesh(edges1, edges2, grid, cmap=style.DENSITY, norm=LogNorm(), rasterized=True)
    bar = fig.colorbar(mesh, ax=ax, pad=0.01, aspect=30)
    bar.set_label("Gaia DR4 binaries per bin", color=style.MUTED)
    bar.outline.set_edgecolor(style.GRID)
    bar.ax.tick_params(colors=style.MUTED)

    cut = heavy[args.heavy_cut]
    ax.axhline(cut, color=style.MUTED, lw=1.2, ls=(0, (5, 4)))
    ax.text(0.105, cut * 1.08, f"heavy: above {cut:g} M☉", color=style.MUTED, fontsize=13)

    ax.vlines(m1, lo, hi, color=style.CANDIDATE, lw=1.2, alpha=0.7)
    ax.scatter(m1, m2, s=42, color=style.CANDIDATE, edgecolor=style.SURFACE, lw=1.2, zorder=3,
               label=f"heavy and dark companions ({len(cands)})")

    top = cands[0]
    ax.scatter([m1[0]], [m2[0]], s=260, facecolor="none", edgecolor=style.TEXT, lw=2, zorder=4)
    ax.annotate(
        f"Gaia DR4 {top['source_id']}\ncompanion {m2[0]:.0f} M☉ ({lo[0]:.0f}–{hi[0]:.0f})",
        xy=(m1[0], m2[0]), xytext=(m1[0] * 1.6, m2[0] * 1.35), color=style.TEXT, fontsize=14,
        arrowprops={"arrowstyle": "-", "color": style.TEXT, "lw": 1.2},
    )

    ax.set(xscale="log", yscale="log", xlim=(0.1, 30), ylim=(0.03, 150),
           xlabel="Mass of the visible star (M☉)", ylabel="Mass of the unseen companion (M☉)")
    ax.set_title(f"{total:,} binaries in Gaia DR4: which hold something heavy and dark?",
                 loc="left", pad=14)
    ax.legend(loc="lower right", frameon=False)
    style.save(fig, args.out)


if __name__ == "__main__":
    main()
