"""The orbit model: Kepler, Thiele-Innes, and the masses, checked against DR4's numbers."""

import numpy as np

from orbit import (campbell_to_thiele_innes, companion_mass, eccentric_anomaly,
                   orbital_parallax, thiele_innes_to_campbell)

# DR4's black-hole catalogue, for this star (Gaia BH15): its orbit and its result.
A0, K, PERIOD_D, ECC, INC = 4.6023877298, 56.805020907, 2620.7482638, 0.4901386268, 103.48484144


def test_kepler_solved():
    M = np.linspace(-10, 10, 400)
    for e in (0.0, 0.49, 0.9):
        E = eccentric_anomaly(M, e)
        assert np.allclose(E - e * np.sin(E), M, atol=1e-10)


def test_thiele_innes_round_trip():
    rng = np.random.default_rng(20261202)
    cases = [(4.6, 103.5, 19.16, 58.15)] + [
        (rng.uniform(0.5, 30), rng.uniform(1, 179), rng.uniform(0, 360), rng.uniform(0, 180))
        for _ in range(10)
    ]
    for a0, inc, omega, Omega in cases:
        back = thiele_innes_to_campbell(*campbell_to_thiele_innes(a0, inc, omega, Omega))
        assert np.allclose(back[:2], (a0, inc), atol=1e-8)
        # omega and Omega come back modulo the usual 180-degree ambiguity of astrometry alone
        same = np.allclose(back[2:], (omega % 360, Omega % 360), atol=1e-6)
        flipped = np.allclose(back[2:], ((omega + 180) % 360, (Omega + 180) % 360), atol=1e-6)
        assert same or flipped


def test_orbital_parallax_reproduces_dr4():
    assert abs(orbital_parallax(A0, K, PERIOD_D / 365.25, ECC, INC) - 0.375217) < 1e-5


def test_companion_mass_reproduces_dr4():
    # a1 = a0 / orbital parallax: DR4's 37.4 solar masses comes from its velocity orbit
    a1 = A0 / orbital_parallax(A0, K, PERIOD_D / 365.25, ECC, INC)
    assert abs(companion_mass(a1, PERIOD_D / 365.25, 0.8) - 37.3954) < 1e-3


def test_companion_mass_vectorised():
    a1 = np.array([1.3, 12.3, 14.5])
    P = np.array([0.5, 7.2, 7.2])
    m1 = np.array([0.9, 0.8, 4.4])
    m2 = companion_mass(a1, P, m1)
    assert m2.shape == (3,)
    assert np.allclose(m2**3 / (m1 + m2) ** 2, a1**3 / P**2, rtol=1e-10)
