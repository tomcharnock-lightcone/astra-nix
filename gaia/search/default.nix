# The search: a sub-analysis in a file of its own. Its environment is the
# top analysis's.
{ lib, ... }:
let
  # The code a recipe runs: only these files, so editing another doesn't
  # change its result.
  code =
    files:
    lib.fileset.toSource {
      root = ./.;
      fileset = lib.fileset.unions files;
    };
  # A TAP query of fetch_binaries.py, run in the sandbox with network access.
  query = name: ''
    cd ${
      code [
        ./src/gaia_archive.py
        ./src/fetch_binaries.py
      ]
    }/src
    python -c 'import sys; from fetch_binaries import ${name} as q; from gaia_archive import tap_query; tap_query(q, sys.argv[1])' $TMPDIR/fetched
    cp $TMPDIR/fetched $out
  '';
in
{
  label = "The search: heavy, dark companions in Gaia DR4";
  description = "Which of Gaia DR4's binary stars hold a companion that is too heavy to be a neutron star and too dark to be an ordinary star? From DR4's binary masses, this part of the analysis keeps those that pass three cuts, each a decision backed by the literature or by what an earlier version of the search found, and lists them heaviest first.";
  tags = [
    "gaia"
    "black-hole"
    "search"
  ];

  outputs = {
    # Fetched from the archive, and fixed by their sha256: lc's committed copies.
    binary_masses = {
      type = "data";
      format = "csv";
      label = "Gaia DR4 binary masses (companion above 1 M☉)";
      description = "The 43,139 binaries in Gaia DR4's nss_masses whose unseen companion's 1σ range lies above 1 M☉, with both masses and the companion's flux ratio. A broad slice: the analysis makes its own cuts.";
      hash = "sha256:45cd1072d6aaf4ea99307aa29b8e73f079382add36917d59969b1f6baf1c27b6";
      command = _: query "BINARY_MASSES";
    };
    binary_mass_counts = {
      type = "data";
      format = "csv";
      label = "All Gaia DR4 binary masses, binned";
      description = "All 558,610 binaries in nss_masses with both masses, counted in bins of 0.05 dex, to show where the heavy companions sit among them.";
      hash = "sha256:9258287035ba9511fe0d76fa7663db94342f24b16643e195dda9448d7d09bab1";
      command = _: query "BINARY_MASS_COUNTS";
    };

    candidates = {
      type = "table";
      format = "csv";
      label = "Heavy, dark companions";
      description = "The binaries whose unseen companion passes the cuts, heaviest first, with Gaia's masses and flux ratio for each.";
      inputs.binaries = "binary_masses";
      decisions = [
        "heavy_cut"
        "dark_cut"
        "darkness_evidence"
      ];
      command =
        { inputs, decisions, ... }:
        "python ${
          code [
            ./src/select_candidates.py
            ./src/cuts.py
          ]
        }/src/select_candidates.py --binaries ${inputs.binaries} --heavy-cut ${decisions.heavy_cut} --dark-cut ${decisions.dark_cut} --darkness-evidence ${decisions.darkness_evidence} --out $out";
    };
  };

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
