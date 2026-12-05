"""A star on a Keplerian orbit around a dark companion, as Gaia sees it.

Gaia measures the star's position along its scan direction, theta. In DR4's model
(documentation, sect. 4.5.1, eq. 4.144) the along-scan position, in mas from the reference
point, is

    w = s*aT + c*dT + t*(s*pmra + c*pmdec) + fw*plx + X*(c*A + s*B) + Y*(c*F + s*G)

with s = sin(theta), c = cos(theta), t the time from J2017.5, fw the parallax factor,
X = cos E - e and Y = sqrt(1 - e^2) sin E for the eccentric anomaly E, and A, B, F, G the
Thiele-Innes constants of the star's orbit on the sky. The star's radial velocity is

    v = gamma + K cos(omega) (cos(nu) + e) - K sin(omega) sin(nu)

for the true anomaly nu. Given the period P, eccentricity e and time of periastron tp, both
are linear in everything else.

The companion gives no light, so the star's own orbit is what Gaia sees. Its size in AU is
a1 = a0 / parallax, and Kepler's third law gives the companion's mass M2 through
M2^3 / (M1 + M2)^2 = a1^3 / P^2 (solar masses, AU, years).
"""

from __future__ import annotations

import numpy as np

AU_KM = 1.495978707e8
YEAR_S = 365.25 * 86400.0


def eccentric_anomaly(mean_anomaly, e):
    """Solve Kepler's equation E - e sin E = M by Newton's method."""
    M = np.asarray(mean_anomaly, dtype=float)
    E = M + e * np.sin(M)
    for _ in range(100):
        step = (E - e * np.sin(E) - M) / (1 - e * np.cos(E))
        E = E - step
        if np.all(np.abs(step) < 1e-13):
            break
    return E


def true_anomaly(E, e):
    return 2 * np.arctan2(np.sqrt(1 + e) * np.sin(E / 2), np.sqrt(1 - e) * np.cos(E / 2))


def astrometric_design(t_yr, theta_rad, parallax_factor, P_yr, e, tp_yr):
    """Columns for aT, dT, pmra, pmdec, plx, A, B, F, G in the along-scan model."""
    s, c = np.sin(theta_rad), np.cos(theta_rad)
    E = eccentric_anomaly(2 * np.pi * (t_yr - tp_yr) / P_yr, e)
    X, Y = np.cos(E) - e, np.sqrt(1 - e * e) * np.sin(E)
    return np.column_stack([s, c, t_yr * s, t_yr * c, parallax_factor, X * c, X * s, Y * c, Y * s])


def rv_design(t_yr, P_yr, e, tp_yr):
    """Columns for gamma, K cos(omega), K sin(omega) in the velocity model."""
    nu = true_anomaly(eccentric_anomaly(2 * np.pi * (t_yr - tp_yr) / P_yr, e), e)
    return np.column_stack([np.ones_like(t_yr), np.cos(nu) + e, -np.sin(nu)])


def thiele_innes_to_campbell(A, B, F, G):
    """The orbit's size a0 (mas), inclination, argument of periastron and node (degrees)."""
    A, B, F, G = map(np.asarray, (A, B, F, G))
    u = (A * A + B * B + F * F + G * G) / 2
    v = A * G - B * F
    a0 = np.sqrt(u + np.sqrt((u + v) * (u - v)))
    w_plus_O = np.arctan2(B - F, A + G)
    w_minus_O = np.arctan2(-B - F, A - G)
    omega = (w_plus_O + w_minus_O) / 2
    Omega = (w_plus_O - w_minus_O) / 2
    # Astrometry alone leaves (omega, Omega) and (omega + 180, Omega + 180) the same: take Omega in [0, 180).
    flip = (Omega < 0) | (Omega >= np.pi)
    Omega = np.where(flip, Omega + np.pi, Omega) % (2 * np.pi)
    omega = np.where(flip, omega + np.pi, omega) % (2 * np.pi)
    inc = np.degrees(np.arccos(np.clip(v / a0**2, -1, 1)))
    return a0, inc, np.degrees(omega), np.degrees(Omega)


def campbell_to_thiele_innes(a0, inc, omega, Omega):
    i, w, O = np.radians(inc), np.radians(omega), np.radians(Omega)
    A = a0 * (np.cos(w) * np.cos(O) - np.sin(w) * np.sin(O) * np.cos(i))
    B = a0 * (np.cos(w) * np.sin(O) + np.sin(w) * np.cos(O) * np.cos(i))
    F = -a0 * (np.sin(w) * np.cos(O) + np.cos(w) * np.sin(O) * np.cos(i))
    G = -a0 * (np.sin(w) * np.sin(O) - np.cos(w) * np.cos(O) * np.cos(i))
    return A, B, F, G


def orbital_parallax(a0_mas, K_kms, P_yr, e, inc_deg):
    """The distance the orbit itself gives, as a parallax (mas).

    The velocities give the star's orbit in km, a1 sin i = K P sqrt(1 - e^2) / (2 pi); the
    wobble gives it in mas. Their ratio is the parallax, with no use of Gaia's parallax.
    """
    a1_au = K_kms * P_yr * YEAR_S * np.sqrt(1 - e**2) / (2 * np.pi) / AU_KM / np.sin(np.radians(inc_deg))
    return a0_mas / a1_au


def companion_mass(a1_au, P_yr, m1_msun):
    """The dark companion's mass from the star's orbit (AU, years, solar masses)."""
    f = np.asarray(a1_au, dtype=float) ** 3 / np.asarray(P_yr, dtype=float) ** 2
    m1 = np.asarray(m1_msun, dtype=float)
    m2 = np.maximum(f, 1.0) + m1  # a start above the root
    for _ in range(200):
        g = m2**3 / (m1 + m2) ** 2 - f
        dg = m2**2 * (m2 + 3 * m1) / (m1 + m2) ** 3
        step = g / dg
        m2 = m2 - step
        if np.all(np.abs(step) < 1e-12 * np.abs(m2)):
            break
    return m2
