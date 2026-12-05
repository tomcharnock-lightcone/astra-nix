"""Figure: the star's three distances, and the companion's mass that each one gives.

Usage:
    python src/plot_distance_check.py --distances distances.json \
        --masses face_value.json calibrated.json baseline.json --out distance_check.png

Each --masses file is a companion_mass result; its `distance` field says which distance it
used.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import style

ROWS = [  # top to bottom
    ("uncalibrated", "Gaia's parallax,\nat face value", style.UNCALIBRATED),
    ("calibrated", "Gaia's parallax,\nzero-point corrected", style.CALIBRATED),
    ("orbital", "The orbit's own distance\n(velocities and positions)", style.ORBITAL),
]
GAP_EDGE = 45  # solar masses: the lower edge of the pair-instability gap (Farmer et al. 2019)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--distances", type=Path, required=True)
    parser.add_argument("--masses", type=Path, nargs="+", required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    dist = json.loads(args.distances.read_text())
    masses = {m["distance"]: m for m in (json.loads(p.read_text()) for p in args.masses)}
    tension = dist["tension_sigma"]

    style.apply_style()
    import matplotlib.pyplot as plt

    fig, ax = plt.subplots(figsize=(12, 6), layout="constrained")
    orbital = dist["parallax_mas"]["orbital"]
    ax.axvspan(orbital["p16"], orbital["p84"], color=style.ORBITAL, alpha=0.12, lw=0)

    for y, (key, label, colour) in zip((2, 1, 0), ROWS):
        p = dist["parallax_mas"][key]
        ax.errorbar(p["median"], y, xerr=[[p["median"] - p["p16"]], [p["p84"] - p["median"]]],
                    fmt="o", ms=11, color=colour, mec=style.SURFACE, mew=2, elinewidth=2.5, capsize=0)
        d = dist["distance_kpc"][key]
        text = f"{d['median']:.2f} kpc"
        if key in masses:
            m = masses[key]["m2_msun"]
            where = "in the gap" if m["median"] > GAP_EDGE else "below the gap"
            text += f"  →  companion {m['median']:.0f} M☉ ({m['p16']:.0f}–{m['p84']:.0f}), {where}"
        if key != "orbital":
            text += f"\n{abs(tension[key + '_vs_orbital']):.1f}σ from the orbit's own distance"
        ax.annotate(text, xy=(p["p84"], y), xytext=(14, 0), textcoords="offset points",
                    va="center", fontsize=13, color=style.TEXT)

    ax.set_yticks([2, 1, 0], [label for _, label, _ in ROWS])
    ax.tick_params(axis="y", length=0)
    ax.set_ylim(-0.6, 2.6)
    lo = min(dist["parallax_mas"][k]["p16"] for k, *_ in ROWS)
    ax.set_xlim(lo - 0.01, lo + 0.21)
    ax.set_xlabel("Parallax (mas): larger is closer")
    ax.grid(axis="x")
    ax.set_title("How far away is it? Three distances, and the mass each one gives", loc="left", pad=14)
    style.save(fig, args.out)


if __name__ == "__main__":
    main()
