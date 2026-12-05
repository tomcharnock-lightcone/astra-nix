"""Figure: the star's wobble on the sky, measured by Gaia, around its fitted orbit.

Usage:
    python src/plot_wobble.py --positions results/star_positions.csv \
        --fit results/baseline/orbit_fit.json --out wobble.png

The fitted motion of a single star (position, proper motion, parallax) is taken away,
leaving the orbit. Each pass measures the star only along its scan, so each pass is drawn as
a short line across the scan, placed where the orbit puts the star at that moment, shifted
along the scan by the pass's mean residual. East is to the left.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np

import style
from gaia_io import T_REF_YR, read_positions
from orbit import astrometric_design, eccentric_anomaly

LINE_MAS = 0.8  # length of each pass's line across the scan


def orbit_xy(t_yr, p):
    """The star's orbital offset on the sky at t: (east, north) in mas, from Thiele-Innes."""
    E = eccentric_anomaly(2 * np.pi * (t_yr - p["tp_yr"]) / p["P_yr"], p["e"])
    X, Y = np.cos(E) - p["e"], np.sqrt(1 - p["e"] ** 2) * np.sin(E)
    return p["B"] * X + p["G"] * Y, p["A"] * X + p["F"] * Y


def wobble_points(pos, p):
    """Per pass: time, scan angle, and the star's offset (east, north) with its residual."""
    lin = np.array([p[k] for k in ("aT", "dT", "pmra", "pmdec", "plx", "A", "B", "F", "G")])
    model = astrometric_design(pos.t_yr, pos.theta_rad, pos.parallax_factor,
                               p["P_yr"], p["e"], p["tp_yr"]) @ lin
    resid = pos.w_mas - model
    t, theta, east, north = [], [], [], []
    for transit in np.unique(pos.transit):
        m = pos.transit == transit
        weight = 1 / pos.sigma_mas[m] ** 2
        tt, th = np.mean(pos.t_yr[m]), np.mean(pos.theta_rad[m])
        r = np.sum(weight * resid[m]) / np.sum(weight)
        x, y = orbit_xy(tt, p)
        t.append(tt)
        theta.append(th)
        east.append(x + r * np.sin(th))   # along the scan, w = east sin(theta) + north cos(theta)
        north.append(y + r * np.cos(th))
    return np.array(t), np.array(theta), np.array(east), np.array(north)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--positions", type=Path, required=True)
    parser.add_argument("--fit", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    fit = json.loads(args.fit.read_text())
    p = fit["parameters"]
    pos = read_positions(args.positions)
    t, theta, east, north = wobble_points(pos, p)

    style.apply_style()
    import matplotlib.pyplot as plt
    from matplotlib.colors import Normalize

    fig, ax = plt.subplots(figsize=(11, 9), layout="constrained")
    full = np.linspace(p["tp_yr"], p["tp_yr"] + p["P_yr"], 600)
    ax.plot(*orbit_xy(full, p), color=style.MUTED, lw=1.2, ls=(0, (2, 3)), label="the rest of the orbit")
    seen = np.linspace(t.min(), t.max(), 400)
    ax.plot(*orbit_xy(seen, p), color=style.TEXT, lw=2, label="the orbit while Gaia watched")
    ax.plot(0, 0, marker="+", ms=16, mew=2, color=style.MUTED)
    ax.annotate("centre of mass", (0, 0), xytext=(8, -16), textcoords="offset points",
                color=style.MUTED, fontsize=12)

    years = 2010 + T_REF_YR + t
    norm = Normalize(years.min(), years.max())
    cmap = style.DENSITY
    for tt, th, x, y in zip(years, theta, east, north):
        dx, dy = -np.cos(th) * LINE_MAS / 2, np.sin(th) * LINE_MAS / 2   # across the scan
        ax.plot([x - dx, x + dx], [y - dy, y + dy], color=cmap(norm(tt)), lw=2.4, solid_capstyle="round")
    bar = fig.colorbar(plt.cm.ScalarMappable(norm=norm, cmap=cmap), ax=ax, pad=0.01, aspect=30)
    bar.set_label("year of each pass", color=style.MUTED)
    bar.outline.set_edgecolor(style.GRID)
    bar.ax.tick_params(colors=style.MUTED)

    a0 = fit["derived"]["a0_mas"]["median"]
    period = fit["derived"]["P_yr"]["median"]
    span = years.max() - years.min()
    length = 2 * a0                                    # the ellipse's long axis, mas
    coin_km = 0.023 * 206264.8e3 / length / 1e3        # a 23 mm coin subtends that from here
    ax.set_title(f"The star's orbit on the sky: an ellipse {length:.1f} mas long,\nthe width of a coin seen from "
                 f"about {round(coin_km, -2):,.0f} km", loc="left", pad=12)
    ax.text(0.02, 0.02, f"Gaia watched for {span:.1f} years of a {period:.1f}-year orbit.\n"
                        "Each line is one pass: it fixes the star along the scan only.",
            transform=ax.transAxes, color=style.MUTED, fontsize=13)
    ax.set_aspect("equal")
    ax.invert_xaxis()   # east to the left, as on the sky
    ax.set_xlabel("east (mas)")
    ax.set_ylabel("north (mas)")
    ax.grid(True)
    ax.legend(loc="upper right", frameon=False)
    style.save(fig, args.out)


if __name__ == "__main__":
    main()
