# The decisions and the universes. The search's decisions are in its own
# directory, and a universe selects them under `search`.
{
  decisions = {
    fit_data = {
      label = "Which of Gaia's measurements the orbit is fitted to";
      rationale = "Gaia measures the star's position on the sky and its radial velocity. The positions give the orbit's shape, size in angle and inclination; the velocities give its size in kilometres, independent of distance. Each alone falls short, so we fit them together.";
      options = {
        positions_and_velocities = {
          label = "Positions and velocities together";
        };
        velocities_only = {
          label = "The radial velocities alone";
          excluded = "Our fit to the velocities alone, which need no distance, bounded the companion's minimum mass only loosely from below and hardly from above.";
          insights = [ "velocities_alone_loose" ];
        };
        positions_only = {
          label = "The positions alone";
          excluded = "Our fit to the positions alone left the companion's mass unconstrained.";
          insights = [ "positions_alone_fail" ];
        };
      };
    };
    outliers = {
      label = "Which position measurements to trust";
      rationale = "DR4's documentation warns that a few position measurements deviate grossly. After a first fit we drop, once, those further from it than five times the typical residual.";
      options = {
        clip_5_sigma = {
          label = "Drop measurements beyond 5 times the typical residual, once";
        };
      };
    };
    noise = {
      label = "How far to believe the stated errors";
      rationale = "Gaia's stated errors can be too small for a given star. We scale the errors of the positions and of the velocities, each by its own factor, until the fit is consistent with them.";
      options = {
        inflate_per_dataset = {
          label = "Scale each data set's errors to fit";
        };
      };
    };
    measurements = {
      label = "What counts as one measurement";
      rationale = "At each transit Gaia measures the star on up to nine CCDs. They share the satellite's pointing and calibration at that moment, so they need not be independent, and our own fit shows they are not. We average each transit's CCDs into one measurement, after dropping the deviating ones.";
      options = {
        per_transit = {
          label = "Each transit's CCD measurements averaged into one";
        };
        per_ccd = {
          label = "Each CCD's measurement on its own";
          excluded = "The CCDs of one transit share part of their error. Fitted one by one, they count it several times and make the orbit look more precise than it is.";
          insights = [ "ccds_share_errors" ];
        };
      };
    };
    primary_mass = {
      label = "The visible star's mass";
      rationale = "The companion's mass depends on the visible star's: for a given orbit, a heavier star means a heavier companion. Gaia gives two values for it.";
      options = {
        gsp_phot = {
          label = "From Gaia's GSP-Phot, as in DR4's binary masses";
          description = "4.38 M☉ (1σ range 4.19–4.56 M☉), from nss_masses.";
          excluded = "GSP-Phot overestimated this star's distance, and so its luminosity and mass, as DR4's black-hole catalogue finds. Our own universe with it showed that it is the route to the 48 M☉ that first put the companion in the gap.";
          insights = [ "dr4_primary_mass_unreliable" "gsp_phot_route" ];
        };
        sed = {
          label = "From the star's spectral energy distribution, as in DR4's black-hole catalogue";
          description = "0.8 ± 0.1 M☉.";
          insights = [ "dr4_primary_mass_unreliable" ];
        };
      };
    };
    distance = {
      label = "The star's distance";
      rationale = "Gaia measures the star's orbit as an angle on the sky; its size in AU, and so the companion's mass, needs the distance. The mass goes roughly as the cube of the distance, so a small offset in the parallax matters.";
      options = {
        uncalibrated = {
          label = "Gaia's parallax as fitted";
        };
        calibrated = {
          label = "Gaia's parallax with its zero-point correction for this star";
          insights = [ "gaia_parallax_offset" ];
        };
        orbital = {
          label = "The orbit's own distance, from the velocities and the orbit on the sky";
          description = "The velocities give the orbit's size in km, the positions give it in mas; their ratio is the parallax, with no use of Gaia's.";
        };
      };
    };
  };
  analyses.search.imports = [ ./search/decisions.nix ];

  universes = {
    baseline = {
      description = "The main route: the search's cuts from the literature, the fit's choices, the visible star's mass from its spectral energy distribution, and the distance from the orbit itself, so that Gaia's parallax and its zero-point correction don't enter.";
      decisions = {
        search = {
          heavy_cut = "above_5_msun";
          dark_cut = "below_0_2";
          darkness_evidence = "measured_flux_ratio";
        };
        fit_data = "positions_and_velocities";
        outliers = "clip_5_sigma";
        noise = "inflate_per_dataset";
        measurements = "per_transit";
        primary_mass = "sed";
        distance = "orbital";
      };
    };
    calibrated_parallax = {
      derivedFrom = "baseline";
      description = "Baseline with the distance from Gaia's parallax with its zero-point correction: a second distance, independent of the orbit's own.";
      decisions.distance = "calibrated";
    };
    face_value_parallax = {
      derivedFrom = "baseline";
      description = "Baseline with Gaia's parallax taken at face value, without its zero-point correction: does the answer survive it?";
      decisions.distance = "uncalibrated";
    };
  };
}
