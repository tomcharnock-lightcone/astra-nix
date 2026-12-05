"""Figure: the companion's mass, by each route, against the mass gap.

Usage:
    python src/plot_mass_gap.py --black-holes dr4_black_holes.csv --candidates candidates.csv \
        --row uncalibrated=face_value.json --row calibrated=calibrated.json \
        --row orbital=baseline.json --out mass_gap.png

Left, for context: Gaia DR4's other black holes, lightest to heaviest. Right, this star,
from Gaia's data: DR4's binary mass for it (the search's first candidate), then our
mass by each route, as the distribution of its draws. A line marks Gaia BH3, the heaviest
stellar black hole known in the Milky Way before DR4.
"""

from __future__ import annotations

import argparse
import csv
import json
from pathlib import Path

import numpy as np

import style

GAP = (45, 130)         # M☉: pair-instability gap (Farmer et al. 2019; Woosley 2017)
GAP_COLOUR = "#d28e05"  # the palette's fourth slot, used only for the gap
BH3_MASS = 32.70        # M☉: Gaia BH3 (Gaia Collaboration, Panuzzo et al. 2024)
STEP_HOLES = 0.55       # x spacing of DR4's black holes
STEP_STAR = 2.6         # x spacing of this star's masses
ROUTES = {  # route: (label, colour)
    "uncalibrated": ("ours:\nparallax at\nface value", style.UNCALIBRATED),
    "calibrated": ("ours:\nparallax,\nzero-point\ncorrected", style.CALIBRATED),
    "orbital": ("ours:\nthe orbit's\nown distance", style.ORBITAL),
}
STAR = "4144158418573343744"


def read_csv(path: Path) -> list[dict[str, str]]:
    with open(path, newline="") as f:
        return list(csv.DictReader(f))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--black-holes", type=Path, required=True)
    parser.add_argument("--candidates", type=Path, required=True)
    parser.add_argument("--row", action="append", required=True, metavar="ROUTE=PATH")
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    holes = sorted((r for r in read_csv(args.black_holes) if r["source_id"] != STAR),
                   key=lambda r: float(r["m2"]))
    first = read_csv(args.candidates)[0]
    rows = [(route, json.loads(Path(path).read_text()))
            for route, path in (item.split("=", 1) for item in args.row)]

    style.apply_style()
    import matplotlib.pyplot as plt

    fig, ax = plt.subplots(figsize=(14, 7.5), layout="constrained")
    ax.axhspan(*GAP, color=GAP_COLOUR, alpha=0.14, lw=0)
    ax.text(0.3, GAP[0] + 1.5, "pair-instability mass gap: theory says no star leaves a black hole here",
            color=GAP_COLOUR, fontsize=13)
    ax.axhline(BH3_MASS, color=style.MUTED, lw=1, ls=(0, (4, 4)))
    ax.text(0.3, BH3_MASS + 1, "Gaia BH3, the heaviest known before DR4", color=style.MUTED, fontsize=12)

    # Context: DR4's other black holes
    for i, r in enumerate(holes):
        m, lo, hi = float(r["m2"]), float(r["m2_lower"]), float(r["m2_upper"])
        ax.errorbar(i * STEP_HOLES, m, yerr=[[m - lo], [hi - m]], fmt="o", ms=7, color=style.MUTED,
                    mec=style.SURFACE, elinewidth=1.5, capsize=0)
    ax.text((len(holes) - 1) * STEP_HOLES / 2, -9, f"Gaia DR4's other {len(holes)} black holes,\n"
            "lightest to heaviest", ha="center", color=style.MUTED, fontsize=13)

    # This star
    x0 = len(holes) * STEP_HOLES + 2.0
    m, lo, hi = (float(first[k]) for k in ("m2", "m2_lower", "m2_upper"))
    ax.errorbar(x0, m, yerr=[[m - lo], [hi - m]], fmt="D", ms=9, mfc="none", mec=style.TEXT,
                color=style.TEXT, elinewidth=1.5, capsize=0)
    ax.text(x0, -3, "DR4:\nbinary\nmasses", ha="center", va="top", fontsize=12, color=style.TEXT)
    for i, (route, mass) in enumerate(rows, start=1):
        x = x0 + STEP_STAR * i
        label, colour = ROUTES[route]
        draws = np.array(mass["draws_m2_msun"])
        parts = ax.violinplot([draws], positions=[x], widths=1.7, showextrema=False)
        for body in parts["bodies"]:
            body.set_facecolor(colour)
            body.set_edgecolor(colour)
            body.set_alpha(0.55)
        med = mass["m2_msun"]["median"]
        ax.plot([x - 0.55, x + 0.55], [med, med], color=style.TEXT, lw=2)
        ax.text(x, -3, label, ha="center", va="top", fontsize=12, color=style.TEXT)
    centre = x0 + STEP_STAR * len(rows) / 2
    ax.text(centre, -21, "this star", ha="center", color=style.MUTED, fontsize=13)

    ax.set_xlim(-0.8, x0 + STEP_STAR * len(rows) + 1.5)
    ax.set_ylim(0, 90)
    ax.set_xticks([])
    ax.spines["bottom"].set_visible(False)
    ax.set_ylabel("Mass of the dark companion (M☉)")
    ax.grid(axis="y")
    ax.set_title("The parallax's zero-point moves the companion across the gap's edge",
                 loc="left", pad=14)
    style.save(fig, args.out)


if __name__ == "__main__":
    main()
