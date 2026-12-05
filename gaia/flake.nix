{
  description = "Gaia's parallax zero-point and the mass of the Milky Way's most massive stellar black hole";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/319e4cebef10cbb636c6ea392137b52ad105336a";
    astra.url = "path:../astra";
    astra.inputs.nixpkgs.follows = "nixpkgs";

    # The Python environment, from the same uv.lock lc used.
    pyproject-nix.url = "github:pyproject-nix/pyproject.nix";
    pyproject-nix.inputs.nixpkgs.follows = "nixpkgs";
    uv2nix.url = "github:pyproject-nix/uv2nix";
    uv2nix.inputs.pyproject-nix.follows = "pyproject-nix";
    uv2nix.inputs.nixpkgs.follows = "nixpkgs";
    pyproject-build-systems.url = "github:pyproject-nix/build-system-pkgs";
    pyproject-build-systems.inputs.pyproject-nix.follows = "pyproject-nix";
    pyproject-build-systems.inputs.uv2nix.follows = "uv2nix";
    pyproject-build-systems.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    inputs:
    let
      lib = inputs.nixpkgs.lib;

      # The environment: Python and the packages uv.lock pins. Only
      # pyproject.toml and uv.lock go in, so editing code doesn't change it.
      workspace = inputs.uv2nix.lib.workspace.loadWorkspace {
        workspaceRoot = lib.fileset.toSource {
          root = ./.;
          fileset = lib.fileset.unions [
            ./pyproject.toml
            ./uv.lock
          ];
        };
      };
      python =
        pkgs: extra:
        (
          (pkgs.callPackage inputs.pyproject-nix.build.packages { python = pkgs.python314; }).overrideScope
          (
            lib.composeManyExtensions [
              inputs.pyproject-build-systems.overlays.default
              (workspace.mkPyprojectOverlay { sourcePreference = "wheel"; })
            ]
          )
        ).mkVirtualEnv "gaia-black-hole-env"
          (
            {
              astropy = [ ];
              matplotlib = [ ];
              numpy = [ ];
              pillow = [ ];
              scipy = [ ];
            }
            // extra
          );

      # The code a recipe runs: only these files, so editing another doesn't
      # change its result. ASTRA declared each as an input for the same reason.
      code =
        files:
        lib.fileset.toSource {
          root = ./.;
          fileset = lib.fileset.unions files;
        };
      style = ./src/style.py;
      archive = ./search/src/gaia_archive.py;

      # One product of fetch_star.py, fetched in the sandbox with network access.
      fetchStar =
        product: from:
        let
          src = code [
            ./src/fetch_star.py
            archive
          ];
        in
        ''
          python ${src}/src/fetch_star.py --product ${product} ${from} --archive ${src}/search/src/gaia_archive.py --out $TMPDIR/fetched
          cp $TMPDIR/fetched $out
        '';
    in
    lib.recursiveUpdate (inputs.astra.lib.mkFlake { inherit inputs; } {
      label = "A dark companion to Gaia DR4 4144158418573343744";
      description = "Gaia DR4 estimates the masses of over half a million binary stars. Searching them for visible stars that orbit something heavy and dark, the heaviest companion belongs to a red giant, Gaia DR4 4144158418573343744, which DR4's binary masses put at 48 M☉ (1σ range 39–60 M☉): inside the pair-instability mass gap, where no star should leave a black hole. We weigh it ourselves from Gaia's position measurements and radial velocities. Gaia's parallax zero-point decides how far towards the gap it lies: uncorrected, the companion has 53.3 (38.0–72.4) M☉, in the gap; corrected, 34.5 (24.8–46.3) M☉; by the orbit's own distance, which needs no parallax and leans towards the correction, 38.7 (32.2–47.9) M☉, below the gap's edge. It is likely the most massive stellar black hole known in the Milky Way, though Gaia's five years, less than one orbit, cannot place it firmly against the gap's edge.";
      tags = [
        "gaia"
        "black-hole"
        "astrometry"
        "example"
      ];

      environment = pkgs: [ (python pkgs { }) ];

      analyses.search.imports = [ ./search ];

      outputs = {
        candidate_search = {
          type = "figure";
          format = "png";
          label = "The search";
          description = "Gaia DR4's binaries by the masses of both stars, with the heavy, dark companions marked and the heaviest named.";
          inputs = {
            candidates = "search.candidates";
            counts = "search.binary_mass_counts";
          };
          decisions = [ "search.heavy_cut" ];
          command =
            { inputs, decisions, ... }:
            let
              src = code [
                ./src/plot_candidate_search.py
                style
                ./search/src/cuts.py
              ];
            in
            "python ${src}/src/plot_candidate_search.py --candidates ${inputs.candidates} --counts ${inputs.counts} --cuts ${src}/search/src/cuts.py --heavy-cut ${decisions.search.heavy_cut} --out $out";
        };

        # The star the search found: its data, fetched from the archives. Each
        # reads the search's candidates in the baseline universe, so the star is
        # fixed by the baseline search. Each is fixed by its sha256, lc's.
        star_catalogue = {
          type = "data";
          format = "csv";
          label = "The star in Gaia DR4's catalogues";
          description = "The star's rows in gaia_source (position, parallax and its tentative bias), nss_two_body_orbit (the orbit from positions and velocities) and nss_masses.";
          inputs.candidates = "search.candidates#baseline";
          hash = "sha256:063707fa8598dd8de55dce8eca7d460525c5ef26e601c88dca234a3afdf902ec";
          command = { inputs, ... }: fetchStar "catalogue" "--candidates ${inputs.candidates}";
        };
        star_positions = {
          type = "data";
          format = "csv";
          label = "The star's individual positions";
          description = "Every position measurement Gaia made of the star: per transit and CCD, along the scan, in mas from the reference point at J2017.5 (DR4 epoch astrometry).";
          inputs.candidates = "search.candidates#baseline";
          hash = "sha256:0a1b0ced7724327c310c92dfcb586389151f4d3c6c712f2ebf649819b608741e";
          command = { inputs, ... }: fetchStar "positions" "--candidates ${inputs.candidates}";
        };
        star_velocities = {
          type = "data";
          format = "csv";
          label = "The star's individual radial velocities";
          description = "Every radial velocity Gaia's spectrometer measured for the star, per transit.";
          inputs.candidates = "search.candidates#baseline";
          hash = "sha256:d654af3aa5f45ecafc353a1904c63fd506ec5dd970ad05b80ac807f95c858b57";
          command = { inputs, ... }: fetchStar "velocities" "--candidates ${inputs.candidates}";
        };
        star_windows = {
          type = "data";
          format = "vot";
          label = "What Gaia's cameras recorded";
          description = "The small CCD windows Gaia sent home around the star at each transit: its own pictures of it (DR4 epoch images, a VOTable).";
          inputs.candidates = "search.candidates#baseline";
          hash = "sha256:39be221e85857eb4a9bfe40c8c7dda54e8688ea95b3365c030d9e009963218d2";
          command = { inputs, ... }: fetchStar "windows" "--candidates ${inputs.candidates}";
        };
        star_field = {
          type = "data";
          format = "jpg";
          label = "The star's field, from Pan-STARRS";
          description = "A Pan-STARRS colour image 0.1 degree across, centred on the star (CDS hips2fits).";
          inputs.catalogue = "star_catalogue";
          hash = "sha256:e92911168f261b0a1d54527c6784014c74a8b8747f16294a7fb955f6b9f25f91";
          command = { inputs, ... }: fetchStar "field" "--catalogue ${inputs.catalogue}";
        };

        orbit_fit = {
          type = "data";
          format = "json";
          label = "The star's orbit";
          description = "The star's orbit fitted to its Gaia positions and velocities together: the parameters, their covariance, and 4000 draws of the orbit's size, shape, inclination, parallax, velocity amplitude and the parallax the orbit itself implies.";
          inputs = {
            positions = "star_positions";
            velocities = "star_velocities";
            catalogue = "star_catalogue";
          };
          decisions = [
            "fit_data"
            "outliers"
            "noise"
            "measurements"
          ];
          command =
            { inputs, decisions, ... }:
            "python ${
              code [
                ./src/fit_orbit.py
                ./src/fitting.py
                ./src/orbit.py
                ./src/gaia_io.py
              ]
            }/src/fit_orbit.py --positions ${inputs.positions} --velocities ${inputs.velocities} --catalogue ${inputs.catalogue} --fit-data ${decisions.fit_data} --outliers ${decisions.outliers} --noise ${decisions.noise} --measurements ${decisions.measurements} --out $out";
        };

        companion_mass = {
          type = "metric";
          format = "json";
          label = "The companion's mass";
          description = "The dark companion's mass in this universe, with the visible star's mass, the parallax and distance, and the star's orbit in AU that it rests on; with 2000 draws.";
          inputs = {
            fit = "orbit_fit";
            catalogue = "star_catalogue";
          };
          decisions = [
            "primary_mass"
            "distance"
          ];
          command =
            { inputs, decisions, ... }:
            "python ${
              code [
                ./src/companion_mass.py
                ./src/orbit.py
                ./src/gaia_io.py
              ]
            }/src/companion_mass.py --fit ${inputs.fit} --catalogue ${inputs.catalogue} --primary-mass ${decisions.primary_mass} --distance ${decisions.distance} --out $out";
        };

        distances = {
          type = "metric";
          format = "json";
          label = "Three distances";
          description = "The star's parallax and distance three ways, uncalibrated, calibrated and the orbit's own, and how far each of Gaia's two is from the orbit's, in sigma.";
          inputs = {
            fit = "orbit_fit#baseline";
            catalogue = "star_catalogue";
          };
          command =
            { inputs, ... }:
            "python ${
              code [
                ./src/distances.py
                ./src/gaia_io.py
              ]
            }/src/distances.py --fit ${inputs.fit} --catalogue ${inputs.catalogue} --out $out";
        };
        distance_check = {
          type = "figure";
          format = "png";
          label = "How far away is it?";
          description = "The three distances side by side, each with the companion's mass it gives and how far it is from the orbit's own distance.";
          inputs = {
            distances = "distances";
            uncalibrated = "companion_mass#face_value_parallax";
            calibrated = "companion_mass#calibrated_parallax";
            orbital = "companion_mass#baseline";
          };
          command =
            { inputs, ... }:
            "python ${
              code [
                ./src/plot_distance_check.py
                style
              ]
            }/src/plot_distance_check.py --distances ${inputs.distances} --masses ${inputs.uncalibrated} ${inputs.calibrated} ${inputs.orbital} --out $out";
        };

        sky_view = {
          type = "figure";
          format = "jpg";
          label = "The star, as a telescope and as Gaia sees it";
          description = "The star's field from Pan-STARRS, 6 arcmin across, beside twelve of the small windows Gaia recorded around it over five years, at their true shape.";
          inputs = {
            field = "star_field";
            windows = "star_windows";
            positions = "star_positions";
          };
          command =
            { inputs, ... }:
            "python ${
              code [
                ./src/plot_sky_view.py
                style
                ./src/gaia_io.py
              ]
            }/src/plot_sky_view.py --field ${inputs.field} --windows ${inputs.windows} --positions ${inputs.positions} --out $out";
        };

        wobble = {
          type = "figure";
          format = "png";
          label = "The star's orbit on the sky";
          description = "The star's orbit on the sky, once its drift and parallax are taken away, with each of Gaia's passes drawn as a line across its scan, and the part of the orbit Gaia covered.";
          inputs = {
            positions = "star_positions";
            fit = "orbit_fit#baseline";
          };
          command =
            { inputs, ... }:
            "python ${
              code [
                ./src/plot_wobble.py
                style
                ./src/gaia_io.py
                ./src/orbit.py
              ]
            }/src/plot_wobble.py --positions ${inputs.positions} --fit ${inputs.fit} --out $out";
        };

        dr4_black_holes = {
          type = "data";
          format = "csv";
          label = "Gaia DR4's black holes";
          description = "The 26 confirmed black holes of DR4's black-hole catalogue (confidence level 1), with both masses, for context.";
          hash = "sha256:899bc61a9e56ab29d09d62926f6161eb464cab2ba468797dfddcb65dde785fea";
          command =
            _:
            let
              src = code [
                ./src/fetch_black_holes.py
                archive
              ];
            in
            ''
              python ${src}/src/fetch_black_holes.py --archive ${src}/search/src/gaia_archive.py --out $TMPDIR/fetched
              cp $TMPDIR/fetched $out
            '';
        };

        mass_gap = {
          type = "figure";
          format = "png";
          label = "Is it in the mass gap?";
          description = "The companion's mass from Gaia's data: DR4's binary mass for it, and ours by each distance, against the pair-instability gap and Gaia BH3, among DR4's other black holes.";
          inputs = {
            black_holes = "dr4_black_holes";
            candidates = "search.candidates#baseline";
            uncalibrated = "companion_mass#face_value_parallax";
            calibrated = "companion_mass#calibrated_parallax";
            orbital = "companion_mass#baseline";
          };
          command =
            { inputs, ... }:
            "python ${
              code [
                ./src/plot_mass_gap.py
                style
              ]
            }/src/plot_mass_gap.py --black-holes ${inputs.black_holes} --candidates ${inputs.candidates} --row uncalibrated=${inputs.uncalibrated} --row calibrated=${inputs.calibrated} --row orbital=${inputs.orbital} --out $out";
        };

        orbit_animation = {
          type = "figure";
          format = "gif";
          label = "The orbit, animated";
          description = "The red giant and its dark companion circling their centre of mass, face-on and to scale against the orbits of Jupiter and Saturn, with the masses and distance of the route named in its title: one period in 96 frames.";
          inputs = {
            fit = "orbit_fit";
            mass = "companion_mass";
          };
          command =
            { inputs, ... }:
            "python ${
              code [
                ./src/animate_orbit.py
                style
                ./src/orbit.py
              ]
            }/src/animate_orbit.py --fit ${inputs.fit} --mass ${inputs.mass} --out $out";
        };

        orbit_parameters = {
          type = "table";
          format = "csv";
          label = "The star's orbit, in numbers";
          description = "The fitted orbit, one parameter per row: period, eccentricity, the orbit's angular size, inclination, velocity amplitude and the two parallaxes, each with its median, 1σ range, and that range's half-width as a percentage.";
          inputs.fit = "orbit_fit#baseline";
          command =
            { inputs, ... }:
            "python ${code [ ./src/table_orbit.py ]}/src/table_orbit.py --fit ${inputs.fit} --out $out";
        };
        masses = {
          type = "table";
          format = "csv";
          label = "The companion's mass, by route";
          description = "One row per distance (orbital: the orbit's own; calibrated: Gaia's parallax with its zero-point correction; uncalibrated: at face value): the parallax and distance, the visible star's mass, the companion's mass with its 1σ range, how far the distance is from the orbit's own in sigma, and the chance, in per cent, that the companion is heavier than Gaia BH3.";
          inputs = {
            distances = "distances";
            orbital = "companion_mass#baseline";
            calibrated = "companion_mass#calibrated_parallax";
            uncalibrated = "companion_mass#face_value_parallax";
          };
          command =
            { inputs, ... }:
            "python ${code [ ./src/table_masses.py ]}/src/table_masses.py --distances ${inputs.distances} --row orbital=${inputs.orbital} --row calibrated=${inputs.calibrated} --row uncalibrated=${inputs.uncalibrated} --out $out";
        };

        ground_comparison = {
          type = "figure";
          format = "png";
          label = "With ground-based velocities";
          description = "Our orbit's period and the companion's mass, from Gaia's measurements with the orbit's own distance, beside DR4's black-hole catalogue, which added ground-based radial velocities: the same values, far more precisely, against Gaia BH3 and the gap's edge.";
          inputs = {
            fit = "orbit_fit#baseline";
            mass = "companion_mass#baseline";
            black_holes = "dr4_black_holes";
          };
          command =
            { inputs, ... }:
            "python ${
              code [
                ./src/plot_ground_comparison.py
                style
              ]
            }/src/plot_ground_comparison.py --fit ${inputs.fit} --mass ${inputs.mass} --black-holes ${inputs.black_holes} --out $out";
        };
      };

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

      universes = {
        baseline = {
          description = "The main route: the search's cuts from the literature, the fit's choices, the visible star's mass from its spectral energy distribution, and the distance from the orbit itself, so that Gaia's parallax and its zero-point correction don't enter.";
          decisions = {
            "search.heavy_cut" = "above_5_msun";
            "search.dark_cut" = "below_0_2";
            "search.darkness_evidence" = "measured_flux_ratio";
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
          decisions = {
            distance = "calibrated";
          };
        };
        face_value_parallax = {
          derivedFrom = "baseline";
          description = "Baseline with Gaia's parallax taken at face value, without its zero-point correction: does the answer survive it?";
          decisions = {
            distance = "uncalibrated";
          };
        };
      };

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
              artifact = "search.candidates#baseline";
            }
            {
              artifact = "candidate_search#baseline";
            }
          ];
        };
        in_the_mass_gap = {
          label = "In the mass gap";
          claim = "At 48 (39–60) M☉ in DR4's binary masses, the heaviest dark companion sits at the lower edge of the pair-instability gap, and would be half as heavy again as Gaia BH3, the heaviest stellar black hole known in the Milky Way before DR4. If that mass is right, no single star should have left it.";
          evidence = [
            {
              artifact = "search.candidates#baseline";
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
              artifact = "search.candidates#baseline";
            }
            {
              artifact = "star_catalogue";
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
              artifact = "companion_mass#baseline";
            }
            {
              artifact = "orbit_fit#baseline";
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
              artifact = "distances";
            }
            {
              artifact = "companion_mass#calibrated_parallax";
            }
          ];
        };
        face_value_in_the_gap = {
          label = "At face value, in the gap";
          claim = "Taken at face value, Gaia's parallax puts the star at 3.16 (3.01–3.32) kpc and the companion at 53.3 (38.0–72.4) M☉, in the gap: the parallax's zero-point alone makes the companion half as heavy again.";
          evidence = [
            {
              artifact = "companion_mass#face_value_parallax";
            }
            {
              artifact = "companion_mass#calibrated_parallax";
            }
          ];
        };
        calibration_confirmed = {
          label = "The orbit leans towards the zero-point correction";
          claim = "The orbit gives a distance that uses no parallax at all. Gaia's parallax with its zero-point correction sits 0.6σ from it, and at face value 1.3σ: the orbit leans towards the correction, without settling the question.";
          evidence = [
            {
              artifact = "distances";
            }
            {
              artifact = "distance_check";
            }
          ];
        };
        conclusion = {
          label = "The zero-point decides how far towards the gap Gaia puts it";
          claim = "From Gaia's data, the parallax zero-point decides how far towards the pair-instability gap Gaia DR4 4144158418573343744, Gaia BH15, lies. Uncorrected, the companion has 53.3 (38.0–72.4) M☉, in the gap; corrected, 34.5 (24.8–46.3) M☉; by the orbit's own distance, which needs no parallax and leans towards the correction, 38.7 (32.2–47.9) M☉, below the gap's lower edge but within reach of it. Gaia's five years cover less than one orbit, so its data alone cannot place the companion firmly against that edge; DR4's black-hole catalogue, adding ground-based velocities that pin the period, finds 37.4 ± 1.7 M☉, below it.";
          evidence = [
            {
              artifact = "masses";
            }
            {
              artifact = "mass_gap";
            }
            {
              artifact = "distance_check";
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
              artifact = "orbit_parameters";
            }
            {
              artifact = "masses";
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
              artifact = "masses";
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
    }) {
      # The project's own tests, as a check beside the analysis's: plain Nix.
      checks = lib.genAttrs [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ] (
        system:
        let
          pkgs = inputs.nixpkgs.legacyPackages.${system};
          view = inputs.self.packages.${system}.default;
        in
        {
          tests =
            pkgs.runCommand "tests"
              {
                nativeBuildInputs = [ (python pkgs { pytest = [ ]; }) ];
                PYTHONDONTWRITEBYTECODE = 1;
              }
              ''
                export HOME=$TMPDIR
                cp -r ${
                  code [
                    ./src
                    ./search/src
                    ./tests
                  ]
                } root
                chmod -R u+w root
                # The tests read the results where lc keeps them, so lay the
                # results view out that way.
                ln -s ${view}/results root/results
                ln -s ${view}/search/results root/search/results
                mkdir -p root/search/data/gaia
                for f in binary_masses binary_mass_counts; do
                  ln -s ${view}/search/results/$f.csv root/search/data/gaia/$f.csv
                done
                cd root
                pytest -q -p no:cacheprovider
                touch $out
              '';
        }
      );
    };
}
