# What was known before, and what the analysis finds. Findings cite
# results as Nix values; prior insights from earlier versions, which were
# lc commits rather than flakes, cite those results by their sha256.
{ config, ... }:
{
  imports = [ ./search/insights.nix ];

  priorInsights = {
    pair_instability_gap = {
      label = "The pair-instability mass gap";
      claim = "Stars are not expected to leave black holes between about 45 and 130 M☉: pair instability blows the heaviest stars apart, or strips them first. The gap's lower edge, near 45 M☉, is robust to the star's metallicity, mixing and winds.";
      evidence = [
        {
          doi = "10.48550/arXiv.1910.12874";
          quote = {
            exact = "Theory predicts the existence of a gap in the BH mass distribution because of pair-instability supernova";
          };
        }
        {
          doi = "10.48550/arXiv.1910.12874";
          quote = {
            exact = "remarkably robust against variations in the metallicity";
          };
        }
        {
          doi = "10.48550/arXiv.1608.08939";
          quote = {
            exact = "No black holes between 52 and 133 solar masses are expected from stellar evolution in close binaries";
          };
        }
      ];
    };
    heaviest_galactic_black_hole = {
      label = "Gaia BH3, the heaviest before DR4";
      claim = "Before DR4, the heaviest stellar black hole known in the Milky Way was Gaia BH3, at 32.70 ± 0.82 M☉.";
      evidence = [
        {
          doi = "10.48550/arXiv.2404.10486";
          quote = {
            exact = "The BH in the Gaia BH3 system is more massive than any other Galactic stellar-origin BH known thus far";
          };
        }
      ];
    };
    gap_black_holes_from_mergers = {
      label = "Black holes in the gap, from mergers";
      claim = "Black holes are seen inside the gap where two black holes merge, as GW190521's heavier black hole was; a merger, not a single star's collapse, is one way into the gap.";
      evidence = [
        {
          doi = "10.48550/arXiv.2009.01075";
          quote = {
            exact = "We infer that the primary black hole mass lies within the gap produced by (pulsational) pair-instability supernova processes";
          };
        }
      ];
    };
    dr4_black_hole_bh15 = {
      label = "DR4's Gaia BH15";
      claim = "Gaia DR4's black-hole catalogue lists this star as Gaia BH15, with a black hole of 37.4 ± 1.7 M☉, the most massive of its 26.";
      evidence = [
        {
          doi = "10.48550/arXiv.2612.04279";
          location = "page=8";
          quote = {
            exact = "Gaia BH15 likely hosts the most massive BH of the sample";
          };
        }
      ];
    };
    dr4_primary_mass_unreliable = {
      label = "The visible star's mass, 0.8 not 4.4";
      claim = "The 4.38 M☉ that Gaia's GSP-Phot pipeline gives the visible star rests on a distance it overestimated; from the star's spectral energy distribution the DR4 black-hole catalogue finds 0.8 ± 0.1 M☉ instead.";
      evidence = [
        {
          doi = "10.48550/arXiv.2612.04279";
          location = "page=8";
          quote = {
            exact = "overestimating the luminosity and temperature, and, consequently, the mass of the primary";
          };
        }
        {
          doi = "10.48550/arXiv.2612.04279";
          location = "page=8";
          quote = {
            exact = "the GSP-Phot parameters are unreliable";
          };
        }
      ];
    };
    gaia_parallax_offset = {
      label = "Gaia's parallax offset";
      claim = "Gaia's parallaxes are offset from the truth by a few tens of microarcseconds, by an amount that depends on the star's magnitude, colour and position on the sky.";
      evidence = [
        {
          doi = "10.48550/arXiv.2012.01742";
          quote = {
            exact = "their parallaxes are biased, that is systematically offset from the expected distribution around zero, by a few tens of microarcsec";
          };
        }
        {
          doi = "10.48550/arXiv.2012.01742";
          quote = {
            exact = "The parallax bias is found to depend in a non-trivial way on (at least) the magnitude, colour, and ecliptic latitude of the source";
          };
        }
      ];
    };
    gsp_phot_route = {
      label = "The route to 48, in our own analysis";
      claim = "With GSP-Phot's 4.37 (4.19–4.56) M☉ for the visible star, our analysis gave the companion 43.0 (38.0–49.1) M☉, close to the 48 (39–60) M☉ of DR4's binary masses: GSP-Phot's stellar mass is the route to the 48 that put it in the gap.";
      evidence = [
        {
          content = "sha256:559de73b7deaaf28c3fda96baafc6b1499e02fd8886f6a22d275890c647f79de";
          description = "companion_mass#gsp_phot_mass, as the lc version of this analysis made it at commit 9fbb2849, while GSP-Phot's mass was still an option";
        }
      ];
    };
    dr4_ground_velocities = {
      label = "DR4's orbit for BH15, with ground-based velocities";
      claim = "For Gaia BH15, DR4's black-hole catalogue fitted the orbit to Gaia's velocities and to ground-based ones of its own, which made the orbit more precise: a period of 2620.7 ± 3.5 days.";
      evidence = [
        {
          doi = "10.48550/arXiv.2612.04279";
          location = "page=4";
          quote = {
            exact = "for BH15, we used RVs from the RVS spectra and from this work";
          };
        }
        {
          doi = "10.48550/arXiv.2612.04279";
          location = "page=4";
          quote = {
            exact = "The precision of the resulting orbital parameters is higher, which reduces the uncertainty of the mass of the dark companion";
          };
        }
        {
          doi = "10.48550/arXiv.2612.04279";
          location = "page=7";
          quote = {
            exact = "2620.7 ± 3.5";
          };
        }
      ];
    };
    positions_alone_fail = {
      label = "The positions alone, in our own analysis";
      claim = "From Gaia's positions alone, which cover less than one of the star's orbits, our fit left the companion's mass unconstrained, 260 (35–1050) M☉: only positions and velocities together pin it down.";
      evidence = [
        {
          content = "sha256:9b6b14f8298dff17a112dbbd35253d9ee4dff19389ece207534f47417ee2c412";
          description = "companion_mass#positions_only, as the lc version of this analysis made it at commit b6cdbb9e, while the positions alone were still an option";
        }
      ];
    };
    ccds_share_errors = {
      label = "The CCDs of one transit share their errors, in our own analysis";
      claim = "Fitted one CCD at a time, the star's positions needed their errors scaled by 1.12 to match their scatter; averaged per transit, by 1.55. CCDs with independent errors would need the same factor both ways: those of one transit share part of theirs.";
      evidence = [
        {
          content = "sha256:b1bb32f4a463068b446807b2cbba6ed3feedfa36f6b13b921c9703f4aa88ceeb";
          description = "orbit_fit#baseline, fitted one CCD at a time, as the lc version of this analysis made it at commit 8a673714";
        }
        {
          content = "sha256:a3d2be531d2850568a9179043431f2db56f67be592b3f686e6ddee487b17e7e6";
          description = "orbit_fit#per_transit, averaged per transit, as the lc version of this analysis made it at commit 8a673714";
        }
      ];
    };
    velocities_alone_loose = {
      label = "The velocities alone, in our own analysis";
      claim = "From Gaia's 16 radial velocities alone, which need no inclination and no distance, the companion's minimum mass came out 48 (28–82) M☉: above any neutron star, but bounded only loosely from below and hardly from above.";
      evidence = [
        {
          content = "sha256:08b5ee5c46357b49c9ca0c4dc6d1e34c46d7f264f7f6ea14ec76397fd31974e0";
          description = "companion_mass#velocities_only, as the lc version of this analysis made it at commit 8a673714, while the velocities alone were still an option";
        }
      ];
    };
  };

  findings = {
    heaviest_dark_companion = {
      label = "The heaviest dark companion";
      claim = "Of 558,610 binaries in Gaia DR4, 61 hold a companion that is heavy (its mass's 1σ range above 5 M☉) and measured to be dark (its flux ratio's 1σ range below 0.2). The heaviest, 48 (39–60) M☉, orbits the red giant Gaia DR4 4144158418573343744; the next is 33 (31–34) M☉.";
      evidence = [
        {
          result = config.results.baseline.search.candidates;
        }
        {
          result = config.results.baseline.candidate_search;
        }
      ];
    };
    in_the_mass_gap = {
      label = "In the mass gap";
      claim = "At 48 (39–60) M☉ in DR4's binary masses, the heaviest dark companion sits at the lower edge of the pair-instability gap, and would be half as heavy again as Gaia BH3, the heaviest stellar black hole known in the Milky Way before DR4. If that mass is right, no single star should have left it.";
      evidence = [
        {
          result = config.results.baseline.search.candidates;
        }
        {
          doi = "10.48550/arXiv.1910.12874";
          quote = {
            exact = "Theory predicts the existence of a gap in the BH mass distribution because of pair-instability supernova";
          };
        }
        {
          doi = "10.48550/arXiv.2404.10486";
          quote = {
            exact = "The BH in the Gaia BH3 system is more massive than any other Galactic stellar-origin BH known thus far";
          };
        }
      ];
    };
    dr4_disagrees_with_itself = {
      label = "Two masses in DR4";
      claim = "Gaia DR4 gives two masses for this companion: 48 (39–60) M☉ in its binary masses, inside the gap, with the visible star at 4.38 M☉; and 37.4 ± 1.7 M☉ in its black-hole catalogue, below the gap, with the visible star at 0.8 M☉. The binary mass needs no parallax: DR4's orbit for the star, its velocity amplitude, period, eccentricity and inclination, with the visible star at 4.38 M☉, gives 48.5 M☉. Which is right turns on the visible star's mass and on the orbit.";
      evidence = [
        {
          result = config.results.baseline.search.candidates;
        }
        {
          result = config.results.baseline.star_catalogue;
        }
        {
          doi = "10.48550/arXiv.2612.04279";
          location = "page=8";
          quote = {
            exact = "Gaia BH15 likely hosts the most massive BH of the sample";
          };
        }
      ];
    };
    mass_from_the_orbit = {
      label = "The companion's mass, from the orbit alone";
      claim = "From Gaia's own positions and velocities, with the visible star at 0.8 M☉ and the distance from the orbit itself, the companion has 38.7 (32.2–47.9) M☉, in agreement with DR4's black-hole catalogue (37.4 ± 1.7 M☉). Its range reaches the gap's lower edge.";
      evidence = [
        {
          result = config.results.baseline.companion_mass;
        }
        {
          result = config.results.baseline.orbit_fit;
        }
        {
          doi = "10.48550/arXiv.2612.04279";
          location = "page=8";
          quote = {
            exact = "Gaia BH15 likely hosts the most massive BH of the sample";
          };
        }
      ];
    };
    two_distances_agree = {
      label = "Two distances agree";
      claim = "The orbit's own distance, 2.84 (2.70–3.02) kpc, and the distance from Gaia's parallax with its zero-point correction, 2.72 (2.61–2.84) kpc, agree. With that parallax the companion has 34.5 (24.8–46.3) M☉.";
      evidence = [
        {
          result = config.results.baseline.distances;
        }
        {
          result = config.results.calibrated_parallax.companion_mass;
        }
      ];
    };
    face_value_in_the_gap = {
      label = "At face value, in the gap";
      claim = "Taken at face value, Gaia's parallax puts the star at 3.16 (3.01–3.32) kpc and the companion at 53.3 (38.0–72.4) M☉, in the gap: the parallax's zero-point alone makes the companion half as heavy again.";
      evidence = [
        {
          result = config.results.face_value_parallax.companion_mass;
        }
        {
          result = config.results.calibrated_parallax.companion_mass;
        }
      ];
    };
    calibration_confirmed = {
      label = "The orbit leans towards the zero-point correction";
      claim = "The orbit gives a distance that uses no parallax at all. Gaia's parallax with its zero-point correction sits 0.6σ from it, and at face value 1.3σ: the orbit leans towards the correction, without settling the question.";
      evidence = [
        {
          result = config.results.baseline.distances;
        }
        {
          result = config.results.baseline.distance_check;
        }
      ];
    };
    conclusion = {
      label = "The zero-point decides how far towards the gap Gaia puts it";
      claim = "From Gaia's data, the parallax zero-point decides how far towards the pair-instability gap Gaia DR4 4144158418573343744, Gaia BH15, lies. Uncorrected, the companion has 53.3 (38.0–72.4) M☉, in the gap; corrected, 34.5 (24.8–46.3) M☉; by the orbit's own distance, which needs no parallax and leans towards the correction, 38.7 (32.2–47.9) M☉, below the gap's lower edge but within reach of it. Gaia's five years cover less than one orbit, so its data alone cannot place the companion firmly against that edge; DR4's black-hole catalogue, adding ground-based velocities that pin the period, finds 37.4 ± 1.7 M☉, below it.";
      evidence = [
        {
          result = config.results.baseline.masses;
        }
        {
          result = config.results.baseline.mass_gap;
        }
        {
          result = config.results.baseline.distance_check;
        }
        {
          doi = "10.48550/arXiv.2612.04279";
          location = "page=7";
          quote = {
            exact = "2620.7 ± 3.5";
          };
        }
      ];
    };
    why_ours_is_wider = {
      label = "Why our mass is less precise than DR4's";
      claim = "By the orbit's own distance our companion has 38.7 (32.2–47.9) M☉, against DR4's 37.4 ± 1.7 M☉: the same mass, less precisely. Gaia's five years cover less than one orbit, so our period, 2590 (2370–2823) days, is uncertain by 9 per cent, against 0.13 per cent with ground-based velocities added; and by the orbit's own distance the mass rests on the period and the velocity amplitude.";
      evidence = [
        {
          result = config.results.baseline.orbit_parameters;
        }
        {
          result = config.results.baseline.masses;
        }
        {
          doi = "10.48550/arXiv.2612.04279";
          location = "page=7";
          quote = {
            exact = "2620.7 ± 3.5";
          };
        }
      ];
    };
    likely_heaviest = {
      label = "Likely heavier than Gaia BH3";
      claim = "By the orbit's own distance, the companion is heavier than Gaia BH3 (32.7 M☉), the heaviest stellar black hole known in the Milky Way before DR4, in 82 per cent of our draws.";
      evidence = [
        {
          result = config.results.baseline.masses;
        }
        {
          doi = "10.48550/arXiv.2404.10486";
          quote = {
            exact = "The BH in the Gaia BH3 system is more massive than any other Galactic stellar-origin BH known thus far";
          };
        }
      ];
    };
  };
}
