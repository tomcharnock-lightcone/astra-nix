"""Figure: the star's field from Pan-STARRS, beside Gaia's own pictures of the star.

Usage:
    python src/plot_sky_view.py --field results/star_field.jpg \
        --windows results/star_windows.vot --positions results/star_positions.csv --out sky_view.png

The field is 0.1 degree (6 arcmin) across, north up and east left, centred on the star. Gaia
sends home only a small window around each star it measures: here AF1's, 18 samples along
the scan by 6 across, about 1.1 by 2.1 arcsec. Twelve of them, spread over the five years,
are shown at their true shape.
"""

from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from matplotlib.colors import LinearSegmentedColormap
from PIL import Image

import style
from gaia_io import T_REF_YR, read_positions, read_windows

FIELD_ARCMIN = 6.0
N_SHOWN = 12
CAMERA = LinearSegmentedColormap.from_list("camera", [style.SURFACE, "#4a4a4a", "#b0b0b0", "#ffffff"])


def pick(windows, n):
    """n windows with a time, evenly spread through the mission."""
    timed = [w for w in windows if np.isfinite(w.t_yr)]
    idx = np.linspace(0, len(timed) - 1, n).round().astype(int)
    return [timed[i] for i in idx]


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--field", type=Path, required=True)
    parser.add_argument("--windows", type=Path, required=True)
    parser.add_argument("--positions", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    field = np.asarray(Image.open(args.field).convert("RGB"))
    windows = pick(read_windows(args.windows, read_positions(args.positions)), N_SHOWN)

    style.apply_style()
    import matplotlib.pyplot as plt

    fig = plt.figure(figsize=(16, 8.4), layout="constrained")
    left, right = fig.subfigures(1, 2, width_ratios=[1.0, 1.05], wspace=0.02)

    ax = left.subplots()
    half = FIELD_ARCMIN / 2
    ax.imshow(field, extent=[half, -half, -half, half], interpolation="lanczos")
    ax.add_patch(plt.Circle((0, 0), 0.22, fill=False, ec=style.ORBITAL, lw=2.2))
    ax.annotate("Gaia DR4\n4144158418573343744", xy=(-0.16, 0.16), xytext=(-1.1, 1.3),
                color=style.TEXT, fontsize=13, ha="left",
                arrowprops={"arrowstyle": "-", "color": style.ORBITAL, "lw": 1.5})
    ax.plot([-1.7, -2.7], [-2.6, -2.6], color=style.TEXT, lw=2.5)        # 1 arcmin scale bar
    ax.text(-2.2, -2.45, "1′", color=style.TEXT, ha="center", fontsize=13)
    # Compass: north up, east left (the x axis runs east to west)
    ax.annotate("", xy=(2.0, 2.45), xytext=(2.0, 1.75),
                arrowprops={"arrowstyle": "->", "color": style.TEXT, "lw": 1.5})
    ax.annotate("", xy=(2.7, 1.75), xytext=(2.0, 1.75),
                arrowprops={"arrowstyle": "->", "color": style.TEXT, "lw": 1.5})
    ax.text(2.0, 2.52, "N", color=style.TEXT, ha="center", va="bottom", fontsize=13)
    ax.text(2.78, 1.75, "E", color=style.TEXT, ha="right", va="center", fontsize=13)
    ax.set_axis_off()
    ax.set_title("The field, 6′ across (Pan-STARRS)", loc="left", fontsize=16)

    axes = right.subplots(3, 4)
    for a, w in zip(axes.flat, windows):
        width = w.samples.shape[0] * w.sample_size_al_mas / 1000    # arcsec along the scan
        height = w.samples.shape[1] * w.sample_size_ac_mas / 1000   # arcsec across it
        shown = np.arcsinh(np.clip(w.samples, 0, None) / np.percentile(w.samples, 60))
        a.imshow(shown.T, cmap=CAMERA, extent=[0, width, 0, height], interpolation="nearest",
                 origin="lower")
        a.set_aspect("equal")
        a.set_axis_off()
        a.set_title(f"{2010 + T_REF_YR + w.t_yr:.1f}", fontsize=12, color=style.MUTED)
    right.suptitle("What Gaia recorded, once per pass: 18 × 6 samples, 1.1″ × 2.1″\n"
                   "(each in its own scan direction, along the scan across the page)",
                   x=0.02, ha="left", fontsize=15, color=style.TEXT)
    right.supxlabel("Gaia's samples are six times longer across the scan than along it:\n"
                    "it measures a star's position precisely only along the scan.",
                    x=0.02, ha="left", fontsize=13, color=style.MUTED)
    style.save(fig, args.out)


if __name__ == "__main__":
    main()
