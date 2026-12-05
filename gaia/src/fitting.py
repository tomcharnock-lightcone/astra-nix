"""Fit the star's orbit to its positions and velocities together.

The period, eccentricity and time of periastron are found by nonlinear least squares;
for each trial of those three, everything else (position, proper motion, parallax, the
Thiele-Innes constants, the systemic velocity and the velocity amplitude) is solved
exactly by linear least squares. Four choices are the analysis's decisions:

- fit_data: positions and velocities together, or either alone
- outliers: which CCD measurements to drop (DR4 warns of a few grossly deviating ones)
- noise: how to treat errors that are too small for the scatter
- measurements: each CCD as its own measurement, or each transit's CCDs averaged into one
  (after the outliers are dropped)

With one kind of measurement alone, the other's parameters are left out of the fit: from
velocities alone there is no orbit on the sky, no inclination and no parallax; from
positions alone there is no velocity amplitude, and so no distance from the orbit itself.

The uncertainty comes from the fit's covariance, as draws from a multivariate normal.
"""

from __future__ import annotations

from dataclasses import dataclass

import numpy as np
from scipy.optimize import least_squares

from gaia_io import Positions, Velocities, per_transit
from orbit import (astrometric_design, orbital_parallax, rv_design,
                   thiele_innes_to_campbell)

OUTLIERS = {"clip_5_sigma": 5.0}
NOISE = {"inflate_per_dataset"}
MEASUREMENTS = {"per_ccd", "per_transit"}
FIT_DATA = {  # (uses positions, uses velocities)
    "positions_and_velocities": (True, True),
    "positions_only": (True, False),
    "velocities_only": (False, True),
}

NAMES = ["P_yr", "e", "tp_yr", "aT", "dT", "pmra", "pmdec", "plx", "A", "B", "F", "G",
         "gamma", "Kc", "Ks"]


POSITION_PARAMS = list(range(3, 12))
VELOCITY_PARAMS = list(range(12, 15))


@dataclass(frozen=True)
class JointFit:
    names: list[str]            # the parameters fitted, in order
    values: np.ndarray
    covariance: np.ndarray
    inflation_positions: float
    inflation_velocities: float
    n_clipped: int
    n_positions: int
    n_velocities: int
    chi2_positions: float
    chi2_velocities: float


def _residuals(active_values, active, pos, vel, fp, fv):
    params = np.zeros(len(NAMES))
    params[active] = active_values
    P, e, tp = params[:3]
    parts = []
    if len(pos.w_mas):
        rp = pos.w_mas - astrometric_design(pos.t_yr, pos.theta_rad, pos.parallax_factor, P, e, tp) @ params[3:12]
        parts.append(rp / (pos.sigma_mas * fp))
    if len(vel.rv_kms):
        rv = vel.rv_kms - rv_design(vel.t_yr, P, e, tp) @ params[12:15]
        parts.append(rv / (vel.sigma_kms * fv))
    return np.concatenate(parts)


def _linear(nonlinear, pos, vel, fp, fv):
    """For given (P, e, tp), the best linear parameters and the weighted residuals.
    A data set with no measurements gives zeros and no residuals."""
    P, e, tp = nonlinear
    lp, lv = np.zeros(9), np.zeros(3)
    rp = rv = np.zeros(0)
    if len(pos.w_mas):
        Dp = astrometric_design(pos.t_yr, pos.theta_rad, pos.parallax_factor, P, e, tp) / (pos.sigma_mas * fp)[:, None]
        lp, *_ = np.linalg.lstsq(Dp, pos.w_mas / (pos.sigma_mas * fp), rcond=None)
        rp = pos.w_mas / (pos.sigma_mas * fp) - Dp @ lp
    if len(vel.rv_kms):
        Dv = rv_design(vel.t_yr, P, e, tp) / (vel.sigma_kms * fv)[:, None]
        lv, *_ = np.linalg.lstsq(Dv, vel.rv_kms / (vel.sigma_kms * fv), rcond=None)
        rv = vel.rv_kms / (vel.sigma_kms * fv) - Dv @ lv
    return lp, lv, np.concatenate([rp, rv])


def _best_nonlinear(pos, vel, fp, fv, P0, e0, tp0):
    best = None
    for dP in (0.9, 1.0, 1.1):
        for de in (-0.1, 0.0, 0.1):
            x0 = [P0 * dP, min(max(e0 + de, 0.0), 0.95), tp0]
            r = least_squares(lambda x: _linear(x, pos, vel, fp, fv)[2], x0,
                              bounds=([0.1, 0.0, tp0 - 30], [100.0, 0.99, tp0 + 30]))
            if best is None or r.cost < best.cost:
                best = r
    return best.x


def _subset(pos: Positions, keep) -> Positions:
    return Positions(*(field[keep] for field in (pos.t_yr, pos.theta_rad, pos.parallax_factor,
                                                 pos.w_mas, pos.sigma_mas, pos.transit)))


def fit_joint(pos: Positions, vel: Velocities, *, P0_yr: float, e0: float, tp0_yr: float,
              outliers: str, noise: str, measurements: str,
              fit_data: str = "positions_and_velocities") -> JointFit:
    if (outliers not in OUTLIERS or noise not in NOISE or measurements not in MEASUREMENTS
            or fit_data not in FIT_DATA):
        raise ValueError(f"unknown option: {fit_data}, {outliers}, {noise}, {measurements}")
    use_pos, use_vel = FIT_DATA[fit_data]
    if not use_pos:
        pos = _subset(pos, np.zeros(len(pos.w_mas), dtype=bool))
    if not use_vel:
        vel = Velocities(vel.t_yr[:0], vel.rv_kms[:0], vel.sigma_kms[:0])
    active = [0, 1, 2] + (POSITION_PARAMS if use_pos else []) + (VELOCITY_PARAMS if use_vel else [])
    fp = fv = 1.0
    n_clipped = 0
    inflations = 4
    if use_pos:
        # outliers: a first fit to each CCD's measurement, and those far from it dropped once,
        # before any averaging, so that a deviating CCD does not pull its transit with it
        nl = _best_nonlinear(pos, vel, fp, fv, P0_yr, e0, tp0_yr)
        rp = _linear(nl, pos, vel, fp, fv)[2][: len(pos.w_mas)]
        keep = np.abs(rp) < OUTLIERS[outliers] * np.sqrt(np.mean(rp**2))
        n_clipped = int(np.sum(~keep))
        pos = _subset(pos, keep)
        inflations = 3
        if measurements == "per_transit":
            pos = per_transit(pos)
    for _ in range(inflations):
        nl = _best_nonlinear(pos, vel, fp, fv, P0_yr, e0, tp0_yr)
        lp, lv, res = _linear(nl, pos, vel, fp, fv)
        rp, rv = res[: len(pos.w_mas)], res[len(pos.w_mas):]
        # inflate_per_dataset: scale each data set's errors until its reduced chi-squared is 1
        if use_pos:
            fp *= np.sqrt(np.sum(rp**2) / (len(rp) - 12))   # 9 linear and 3 orbital parameters
        if use_vel:
            fv *= np.sqrt(np.sum(rv**2) / (len(rv) - 6))    # 3 linear and 3 orbital parameters
    nl = _best_nonlinear(pos, vel, fp, fv, P0_yr, e0, tp0_yr)
    lp, lv, _ = _linear(nl, pos, vel, fp, fv)
    start = np.concatenate([nl, lp, lv])[active]
    final = least_squares(_residuals, start, args=(active, pos, vel, fp, fv))
    covariance = np.linalg.inv(final.jac.T @ final.jac)
    res = final.fun
    return JointFit(
        names=[NAMES[i] for i in active], values=final.x, covariance=covariance,
        inflation_positions=float(fp), inflation_velocities=float(fv),
        n_clipped=n_clipped, n_positions=len(pos.w_mas), n_velocities=len(vel.rv_kms),
        chi2_positions=float(np.sum(res[: len(pos.w_mas)] ** 2)),
        chi2_velocities=float(np.sum(res[len(pos.w_mas):] ** 2)),
    )


def draws(fit: JointFit, n: int, seed: int) -> dict[str, np.ndarray]:
    """Draws of the orbit's physical quantities, from the fit's covariance: those the
    measurements fitted can give."""
    rng = np.random.default_rng(seed)
    x = rng.multivariate_normal(fit.values, fit.covariance, size=n, method="eigh")
    x = x[(x[:, 1] >= 0) & (x[:, 1] < 1) & (x[:, 0] > 0)]
    col = {name: x[:, i] for i, name in enumerate(fit.names)}
    out = {"P_yr": col["P_yr"], "e": col["e"], "tp_yr": col["tp_yr"]}
    if "A" in col:
        a0, inc, omega, Omega = thiele_innes_to_campbell(col["A"], col["B"], col["F"], col["G"])
        out.update(plx_mas=col["plx"], a0_mas=a0, inc_deg=inc, omega_deg=omega, Omega_deg=Omega)
    if "Kc" in col:
        out["K_kms"] = np.hypot(col["Kc"], col["Ks"])
    if "A" in col and "Kc" in col:
        out["plx_orbital_mas"] = orbital_parallax(out["a0_mas"], out["K_kms"], out["P_yr"], out["e"], out["inc_deg"])
    return out
