"""The values behind the search's decisions, by option id (see astra.yaml)."""

# heavy_cut: the companion's mass must exceed this, in solar masses, at its 16th percentile.
HEAVY = {"above_5_msun": 5.0}

# dark_cut: the companion's flux ratio must stay below this at its 84th percentile.
DARK = {"below_0_2": 0.2}

# darkness_evidence: whether the flux ratio must have been measured. For position-only
# solutions Gaia has no flux ratio, and records its bounds as 0 and 0: the companion is
# assumed dark. assumed_flux_ratio is excluded in astra.yaml; it is here so that the
# difference can be seen.
MEASURED = {"measured_flux_ratio": True, "assumed_flux_ratio": False}
