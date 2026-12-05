# What the search's decisions rest on.
{
  priorInsights = {
    heaviest_neutron_star = {
      label = "Heaviest neutron star";
      claim = "The heaviest well-measured neutron star, PSR J0952-0607, has 2.35 ± 0.17 solar masses.";
      evidence = [
        {
          doi = "10.48550/arXiv.2207.05124";
          quote = {
            exact = "the largest well-measured mass found to date";
          };
        }
      ];
    };
    black_hole_lower_mass_gap = {
      label = "No black holes below about 5 M☉";
      claim = "Black holes are not seen between about 2 and 5 solar masses: their mass distribution starts above about 4.3 solar masses, leaving a gap above the heaviest neutron stars.";
      evidence = [
        {
          doi = "10.48550/arXiv.1006.2834";
          quote = {
            exact = "absence of black holes in the 2-5 solar mass range";
          };
        }
        {
          doi = "10.48550/arXiv.1011.1459";
          quote = {
            exact = "strong evidence of a gap between the maximum neutron star mass and the lower bound on black hole masses";
          };
        }
      ];
    };
    flux_ratio_measures_companion_light = {
      label = "Gaia's flux ratio";
      claim = "Gaia's binary-mass tables give the flux ratio, the companion's light over the visible star's; near zero, the companion adds no light.";
      evidence = [
        {
          doi = "10.48550/arXiv.2206.05595";
          quote = {
            exact = "The astrometric binaries give access to an astrometric mass function which depends on the flux ratio";
          };
        }
      ];
    };
    flux_ratio_needs_velocities = {
      label = "No flux ratio from positions alone";
      claim = "For a binary whose orbit Gaia knows from positions alone, the flux ratio is not known, so the masses can only be bounded.";
      evidence = [
        {
          doi = "10.48550/arXiv.2206.05595";
          location = "page=16";
          quote = {
            exact = "For Orbital solutions, only upper and lower values can be derived as the flux ratio is not known";
          };
        }
      ];
    };
    dark_by_assumption = {
      label = "Dark by assumption, in our first search";
      claim = "In our first search, with dark_cut alone, 32 of the 93 heavy companions had no measured flux ratio: their orbits come from positions alone, and Gaia records the ratio's bounds as 0 and 0. They passed because Gaia assumed them dark.";
      evidence = [
        {
          content = "sha256:e20daf8411f489003feb1558c8c9869ff4865f01feab5a5e7e842e97e73160cd";
          description = "candidates#baseline of the first search, as the lc version of this analysis made it at commit 0d055025, before darkness had to be measured";
        }
      ];
    };
    heavy_stars_are_bright = {
      label = "Heavy stars are bright";
      claim = "An ordinary star of 5 solar masses is hundreds of times more luminous than a Sun-like star, so a heavy companion that adds no light is not an ordinary star.";
      evidence = [
        {
          doi = "10.48550/arXiv.2209.06833";
          quote = {
            exact = "500 times more luminous than the entire system";
          };
        }
      ];
    };
  };
}
