"""Read Gaia DR4's files for one star: its catalogue row, positions, velocities and windows.

Times are in Julian years from J2017.5, DR4's reference epoch.
"""

from __future__ import annotations

import csv
import math
from dataclasses import dataclass
from pathlib import Path

import numpy as np

NS_PER_YEAR = 365.25 * 86400 * 1e9
T_REF_YR = 7.5  # J2017.5, in Julian years from J2010.0, where DR4 counts time from


@dataclass(frozen=True)
class Positions:
    """One entry per CCD measurement along the scan, or per transit once averaged."""

    t_yr: np.ndarray            # barycentric time, years from J2017.5
    theta_rad: np.ndarray       # scan position angle
    parallax_factor: np.ndarray # along-scan parallax factor
    w_mas: np.ndarray           # along-scan position, mas from the reference point
    sigma_mas: np.ndarray       # its uncertainty
    transit: np.ndarray         # the transit it belongs to


@dataclass(frozen=True)
class Velocities:
    t_yr: np.ndarray
    rv_kms: np.ndarray
    sigma_kms: np.ndarray


def _array(text: str) -> list[float]:
    """A DR4 array field, "(v1, v2, ...)", as floats; anything unreadable becomes NaN."""
    text = text.strip().strip("()")
    values = []
    for item in text.split(",") if text else []:
        item = item.strip()
        try:
            values.append(float(item))
        except ValueError:
            values.append(math.nan)
    return values


def _flags(text: str) -> list[bool]:
    return [item.strip() == "true" for item in text.strip().strip("()").split(",")] if text.strip() else []


def _rows(path: Path):
    with open(path, newline="") as f:
        yield from csv.DictReader(line for line in f if not line.startswith("#"))


def read_catalogue(path: Path) -> dict[str, float | str]:
    """The star's catalogue row; numbers as floats, the source_id and names as text."""
    row = next(_rows(path))
    out: dict[str, float | str] = {}
    for key, value in row.items():
        if key == "source_id":
            out[key] = value
            continue
        try:
            out[key] = float(value)
        except ValueError:
            out[key] = value
    return out


def read_positions(path: Path) -> Positions:
    """Every along-scan measurement in the astrometric field that DR4's solution used.

    Index 0 of each per-CCD array is the sky mapper, which is skipped; indices 1 to 9 are
    the astrometric field CCDs AF1 to AF9 (AF9 is missing on some transits). A CCD counts
    if DR4's solution used it (used_by_agis_al) and its position and error are numbers.
    """
    cols: dict[str, list[float]] = {k: [] for k in ("t", "theta", "fw", "w", "s", "transit")}
    for row in _rows(path):
        bary_ns = float(row["obs_time_bary_corr"] or 0.0)
        times, angles = _array(row["obs_time_tcb"]), _array(row["scan_pos_angle"])
        w, s = _array(row["centroid_pos_al"]), _array(row["centroid_pos_error_al"])
        used = _flags(row["used_by_agis_al"])
        for k in range(1, len(w)):
            if k >= len(used) or not used[k] or not (math.isfinite(w[k]) and math.isfinite(s[k])):
                continue
            cols["t"].append((times[k] + bary_ns) / NS_PER_YEAR - T_REF_YR)
            cols["theta"].append(math.radians(angles[k]))
            cols["fw"].append(float(row["parallax_factor_al"]))
            cols["w"].append(w[k])
            cols["s"].append(s[k])
            cols["transit"].append(int(row["transit_id"]))
    a = {k: np.array(v) for k, v in cols.items()}
    return Positions(a["t"], a["theta"], a["fw"], a["w"], a["s"], a["transit"].astype(np.int64))


def read_velocities(path: Path) -> Velocities:
    """The radial velocities DR4 marks valid. obs_time_rv is in days from J2010.0."""
    t, v, s = [], [], []
    for row in _rows(path):
        if row["rv_validity_flag"] != "true":
            continue
        try:
            tt, vv, ss = float(row["obs_time_rv"]), float(row["radial_velocity"]), float(row["radial_velocity_error"])
        except ValueError:
            continue
        if all(map(math.isfinite, (tt, vv, ss))):
            t.append(tt / 365.25 - T_REF_YR)
            v.append(vv)
            s.append(ss)
    return Velocities(np.array(t), np.array(v), np.array(s))


@dataclass(frozen=True)
class Window:
    """One of Gaia's own CCD windows around the star: a small image, in electrons."""

    transit: int
    t_yr: float                 # years from J2017.5, the mean of the transit's positions
    samples: np.ndarray         # shape (along scan, across scan)
    sample_size_al_mas: float
    sample_size_ac_mas: float


def read_windows(path: Path, positions: Positions | None = None) -> list[Window]:
    """The AF1 window of each transit where it is two-dimensional (g_class 0 or 1, G <= 13).

    Per DR4's datamodel, af19_samples lists AF1 first, in the order read off the CCD: for
    a 2-D window, the across-scan samples of each along-scan (TDI) line, line by line. AF1
    holds n_samp_al[1] x n_samp_ac[1] samples (18 x 6). The archive serves only the first
    156 samples of af19_samples for these transits, but AF1's 108 are complete.
    """
    from astropy.io.votable import parse  # only this reader needs astropy

    table = parse(str(path)).get_first_table().array
    times = {}
    if positions is not None:
        for transit in np.unique(positions.transit):
            times[int(transit)] = float(np.mean(positions.t_yr[positions.transit == transit]))
    windows = []
    for row in table:
        n_al = int(np.ma.getdata(row["n_samp_al"])[1])
        n_ac = int(np.ma.getdata(row["n_samp_ac"])[1])
        if int(row["g_class"]) > 1 or n_ac < 2:
            continue
        samples = np.asarray(np.ma.getdata(row["af19_samples"]), dtype=float)[: n_al * n_ac]
        if samples.size < n_al * n_ac or not np.all(np.isfinite(samples)):
            continue
        transit = int(row["transit_id"])
        windows.append(Window(
            transit=transit, t_yr=times.get(transit, math.nan),
            samples=samples.reshape(n_al, n_ac),
            sample_size_al_mas=float(np.ma.getdata(row["sample_size_al"])[1]),
            sample_size_ac_mas=float(np.ma.getdata(row["sample_size_ac"])[1]),
        ))
    return sorted(windows, key=lambda w: (w.t_yr, w.transit))


def per_transit(pos: Positions) -> Positions:
    """Average each transit's CCD measurements into one, weighting by their errors."""
    out: dict[str, list[float]] = {k: [] for k in ("t", "theta", "fw", "w", "s", "transit")}
    for transit in np.unique(pos.transit):
        m = pos.transit == transit
        weight = 1 / pos.sigma_mas[m] ** 2
        out["t"].append(np.mean(pos.t_yr[m]))
        out["theta"].append(np.mean(pos.theta_rad[m]))
        out["fw"].append(pos.parallax_factor[m][0])
        out["w"].append(np.sum(weight * pos.w_mas[m]) / np.sum(weight))
        out["s"].append(1 / np.sqrt(np.sum(weight)))
        out["transit"].append(transit)
    a = {k: np.array(v) for k, v in out.items()}
    return Positions(a["t"], a["theta"], a["fw"], a["w"], a["s"], a["transit"].astype(np.int64))
