"""Colours, type and saving for every figure: a dark background, for projection.

The three series colours are the dark-surface steps of a validated categorical palette
(all pairs pass colour-blind and normal-vision separation on #191919). Each keeps one
meaning across the analysis.
"""

from __future__ import annotations

from pathlib import Path

import matplotlib

matplotlib.use("Agg")

import matplotlib.pyplot as plt  # noqa: E402
from matplotlib.colors import LinearSegmentedColormap  # noqa: E402

SURFACE = "#191919"
TEXT = "#efefef"
MUTED = "#9c9c9c"
GRID = "#383838"

BLUE = "#338ced"
ORANGE = "#e76624"
AQUA = "#00a888"

# Roles.
CANDIDATE = ORANGE  # a heavy, dark companion found by the search
UNCALIBRATED = ORANGE
CALIBRATED = BLUE
ORBITAL = AQUA

# Magnitude (counts): one hue, from the dark surface towards light.
DENSITY = LinearSegmentedColormap.from_list(
    "density", ["#0e3d7e", "#1757ac", "#2370cd", "#338ced", "#6aabf1", "#b6d5f8"]
)


def apply_style() -> None:
    """Set matplotlib's defaults for the analysis's figures."""
    plt.rcParams.update({
        "figure.facecolor": SURFACE,
        "axes.facecolor": SURFACE,
        "savefig.facecolor": SURFACE,
        "axes.edgecolor": GRID,
        "axes.labelcolor": TEXT,
        "axes.titlecolor": TEXT,
        "text.color": TEXT,
        "xtick.color": MUTED,
        "ytick.color": MUTED,
        "grid.color": GRID,
        "grid.linewidth": 0.6,
        "legend.facecolor": SURFACE,
        "legend.edgecolor": GRID,
        "legend.labelcolor": TEXT,
        "font.family": "DejaVu Sans",
        "font.size": 14,
        "axes.titlesize": 18,
        "axes.labelsize": 15,
        "axes.spines.top": False,
        "axes.spines.right": False,
        "svg.hashsalt": "gaia-black-hole",
    })


def save(fig, path: Path) -> None:
    """Write a figure, the same bytes on every run: PNG for plots, JPEG for photographs."""
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.suffix.lower() in (".jpg", ".jpeg"):
        fig.savefig(path, dpi=150, pil_kwargs={"quality": 90, "optimize": True})
    else:
        fig.savefig(path, dpi=150, metadata={"Software": None})
    plt.close(fig)
