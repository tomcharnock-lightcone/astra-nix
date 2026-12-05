# The search's decisions.
{
  decisions = {
    heavy_cut = {
      label = "How heavy counts as heavy";
      rationale = "A black hole must outweigh the heaviest neutron stars, about 2.35 M☉, and black holes are not seen below about 5 M☉. DR4 gives each mass with its 1σ confidence interval and nothing finer, so we keep companions whose whole interval lies above 5 M☉: a mass's uncertainty is then unlikely to let a neutron star through.";
      options = {
        above_5_msun = {
          label = "The companion's 1σ range lies above 5 M☉";
          insights = [ "heaviest_neutron_star" "black_hole_lower_mass_gap" ];
        };
      };
    };
    dark_cut = {
      label = "How dark counts as dark";
      rationale = "An ordinary star of 5 M☉ or more would add light comparable to the visible star's, or far more: a flux ratio, the companion's light over the visible star's, near or above 1. For the heavy companions in this slice of DR4, Gaia measures the flux ratio with a 1σ uncertainty of typically 0.04 to 0.14. We keep systems whose whole 1σ range lies below 0.2: a dark companion measured that well stays below it, an ordinary star of several M☉ does not.";
      options = {
        below_0_2 = {
          label = "The flux ratio's 1σ range lies below 0.2";
          insights = [ "flux_ratio_measures_companion_light" "heavy_stars_are_bright" ];
        };
      };
    };
    darkness_evidence = {
      label = "What counts as evidence that the companion is dark";
      rationale = "Gaia measures a companion's flux ratio only where it combines positions with velocities. For an orbit from positions alone it has none, and records the ratio's bounds as 0 and 0: the companion is assumed dark, and so passes the darkness cut whatever it is.";
      options = {
        measured_flux_ratio = {
          label = "The flux ratio must have been measured";
          insights = [ "flux_ratio_needs_velocities" "dark_by_assumption" ];
        };
        assumed_flux_ratio = {
          label = "An assumed flux ratio of 0 counts as dark";
          excluded = "Our first search allowed it, and found that a third of its dark companions were dark only because Gaia had assumed so. A flux ratio of 0 assumed for a position-only solution is not evidence that the companion gives no light.";
          insights = [ "flux_ratio_needs_velocities" "dark_by_assumption" ];
        };
      };
    };
  };
}
