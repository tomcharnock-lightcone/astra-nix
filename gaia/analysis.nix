# The analysis in one universe: plain derivations, each with its meta.
# `universe` is the universe's selections; `results` is every universe's
# results, for those that read another universe's.
{
  lib,
  pkgs,
  env,
  universe,
  results,
}:
let
  # The code a result runs: only these files, so editing another doesn't
  # change it.
  code =
    files:
    lib.fileset.toSource {
      root = ./.;
      fileset = lib.fileset.unions files;
    };
  style = ./src/style.py;

  # A Python script's result: runCommand with the environment, and a scratch
  # HOME, where matplotlib writes its cache.
  run =
    name: meta: script:
    pkgs.runCommand name {
      nativeBuildInputs = [ env ];
      inherit meta;
    } ''
      export HOME=$TMPDIR
      ${script}
    '';

  # URLs for fetchurl: a synchronous query of Gaia's archive, and a product
  # of the star from its DataLink service.
  star = import ./star.nix;
  tap =
    query:
    "https://gea.esac.esa.int/tap-server/tap/sync?REQUEST=doQuery&LANG=ADQL&FORMAT=csv&QUERY=${lib.strings.escapeURL query}";
  datalink =
    kind: format:
    "https://gea.esac.esa.int/data-server/data?RETRIEVAL_TYPE=${kind}&ID=${lib.strings.escapeURL "Gaia DR4 ${star.source_id}"}&RELEASE=${lib.strings.escapeURL "Gaia DR4"}&DATA_STRUCTURE=DATAMODEL_STANDARD&FORMAT=${format}";

  # The companion's mass in each universe that sets the distance.
  mass = {
    orbital = results.baseline.companion_mass;
    calibrated = results.calibrated_parallax.companion_mass;
    uncalibrated = results.face_value_parallax.companion_mass;
  };
in
lib.fix (self: {
  search = import ./search {
    inherit lib pkgs env;
    universe = universe.search;
  };

  candidate_search =
    run "candidate_search.png"
      {
        description = "The search";
        longDescription = "Gaia DR4's binaries by the masses of both stars, with the heavy, dark companions marked and the heaviest named.";
        astra.type = "figure";
      }
      (
        let
          src = code [
            ./src/plot_candidate_search.py
            style
            ./search/src/cuts.py
          ];
        in
        "python ${src}/src/plot_candidate_search.py --candidates ${self.search.candidates} --counts ${self.search.binary_mass_counts} --cuts ${src}/search/src/cuts.py --heavy-cut ${universe.search.heavy_cut} --out $out"
      );

  # The star's data, downloaded from the archives. Each is fixed by its
  # sha256, lc's.
  star_catalogue = pkgs.fetchurl {
    name = "star_catalogue.csv";
    url = tap ''
      SELECT g.source_id, g.ra, g.dec, g.l, g.b, g.parallax, g.parallax_error,
             g.tentative_parallax_bias, g.pmra, g.pmdec, g.phot_g_mean_mag, g.bp_rp,
             o.solution_type, o.period, o.period_error, o.eccentricity, o.eccentricity_error,
             o.t_periastron, o.t_periastron_error, o.semi_amplitude_primary,
             o.semi_amplitude_primary_error, o.semi_major_axis, o.semi_major_axis_error,
             o.inclination, o.inclination_error,
             m.m1, m.m1_lower, m.m1_upper, m.m2, m.m2_lower, m.m2_upper, m.combination_method
      FROM gaiadr4.gaia_source AS g
      JOIN gaiadr4.nss_two_body_orbit AS o ON o.source_id = g.source_id
      JOIN gaiadr4.nss_masses AS m ON m.source_id = g.source_id
      WHERE g.source_id = ${star.source_id}
    '';
    hash = "sha256-BjcH+oWY3Y3lXc6Oyn1GBSXF7ybmAciNyiNKOv35Auw=";
    meta = {
      description = "The star in Gaia DR4's catalogues";
      longDescription = "The star's rows in gaia_source (position, parallax and its tentative bias), nss_two_body_orbit (the orbit from positions and velocities) and nss_masses.";
      astra.type = "data";
    };
  };
  star_positions = pkgs.fetchurl {
    name = "star_positions.csv";
    url = datalink "EPOCH_ASTROMETRY" "csv";
    hash = "sha256-ChsM7XckMnwxDJLfy1hjiRUfTTxscS8uv2SYGbYIdB4=";
    meta = {
      description = "The star's individual positions";
      longDescription = "Every position measurement Gaia made of the star: per transit and CCD, along the scan, in mas from the reference point at J2017.5 (DR4 epoch astrometry).";
      astra.type = "data";
    };
  };
  star_velocities = pkgs.fetchurl {
    name = "star_velocities.csv";
    url = datalink "EPOCH_PARAMETERS_RVS_SINGLE" "csv";
    hash = "sha256-1lSvOqX0Xsr8NToZBMY/1QbsXdlwrQW4CsgH+VyFi1c=";
    meta = {
      description = "The star's individual radial velocities";
      longDescription = "Every radial velocity Gaia's spectrometer measured for the star, per transit.";
      astra.type = "data";
    };
  };
  star_windows = pkgs.fetchurl {
    name = "star_windows.vot";
    url = datalink "EPOCH_IMAGE" "votable";
    hash = "sha256-Ob4iHoWFfrSpv+QMjH3aVOhojqlbM2XAMNngCZYyGNI=";
    meta = {
      description = "What Gaia's cameras recorded";
      longDescription = "The small CCD windows Gaia sent home around the star at each transit: its own pictures of it (DR4 epoch images, a VOTable).";
      astra.type = "data";
    };
  };
  star_field = pkgs.fetchurl {
    name = "star_field.jpg";
    url = "https://alasky.cds.unistra.fr/hips-image-services/hips2fits?hips=CDS/P/PanSTARRS/DR1/color-z-zg-g&width=1000&height=1000&fov=0.1&projection=TAN&coordsys=icrs&format=jpg&ra=${star.ra}&dec=${star.dec}";
    hash = "sha256-6SkRFo8mGwodVFJ8Z4QBTHSouHR/FilKf7lV9rnyX5E=";
    meta = {
      description = "The star's field, from Pan-STARRS";
      longDescription = "A Pan-STARRS colour image 0.1 degree across, centred on the star (CDS hips2fits).";
      astra.type = "data";
    };
  };
  # DR4's black-hole catalogue (Gaia Collaboration 2026, arXiv:2612.04279).
  dr4_black_holes = pkgs.fetchurl {
    name = "dr4_black_holes.csv";
    url = tap ''
      SELECT gaia_black_hole_name, source_id, m1, m1_lower, m1_upper, m2, m2_lower, m2_upper,
             period, period_error, parallax, phot_g_mean_mag
      FROM gaiadr4.bh_two_body_orbit
      WHERE confidence_level = 1
      ORDER BY gaia_black_hole_candidate_id
    '';
    hash = "sha256-iZvGGp5WqynQnWKSb2Fh60ZMqyukaHl9/dy2Xd54X+o=";
    meta = {
      description = "Gaia DR4's black holes";
      longDescription = "The 26 confirmed black holes of DR4's black-hole catalogue (confidence level 1), with both masses, for context.";
      astra.type = "data";
    };
  };

  orbit_fit =
    run "orbit_fit.json"
      {
        description = "The star's orbit";
        longDescription = "The star's orbit fitted to its Gaia positions and velocities together: the parameters, their covariance, and 4000 draws of the orbit's size, shape, inclination, parallax, velocity amplitude and the parallax the orbit itself implies.";
        astra.type = "data";
      }
      "python ${
        code [
          ./src/fit_orbit.py
          ./src/fitting.py
          ./src/orbit.py
          ./src/gaia_io.py
        ]
      }/src/fit_orbit.py --positions ${self.star_positions} --velocities ${self.star_velocities} --catalogue ${self.star_catalogue} --fit-data ${universe.fit_data} --outliers ${universe.outliers} --noise ${universe.noise} --measurements ${universe.measurements} --out $out";

  companion_mass =
    run "companion_mass.json"
      {
        description = "The companion's mass";
        longDescription = "The dark companion's mass in this universe, with the visible star's mass, the parallax and distance, and the star's orbit in AU that it rests on; with 2000 draws.";
        astra.type = "metric";
      }
      "python ${
        code [
          ./src/companion_mass.py
          ./src/orbit.py
          ./src/gaia_io.py
        ]
      }/src/companion_mass.py --fit ${self.orbit_fit} --catalogue ${self.star_catalogue} --primary-mass ${universe.primary_mass} --distance ${universe.distance} --out $out";

  distances =
    run "distances.json"
      {
        description = "Three distances";
        longDescription = "The star's parallax and distance three ways, uncalibrated, calibrated and the orbit's own, and how far each of Gaia's two is from the orbit's, in sigma.";
        astra.type = "metric";
      }
      "python ${
        code [
          ./src/distances.py
          ./src/gaia_io.py
        ]
      }/src/distances.py --fit ${results.baseline.orbit_fit} --catalogue ${self.star_catalogue} --out $out";

  distance_check =
    run "distance_check.png"
      {
        description = "How far away is it?";
        longDescription = "The three distances side by side, each with the companion's mass it gives and how far it is from the orbit's own distance.";
        astra.type = "figure";
      }
      "python ${
        code [
          ./src/plot_distance_check.py
          style
        ]
      }/src/plot_distance_check.py --distances ${self.distances} --masses ${mass.uncalibrated} ${mass.calibrated} ${mass.orbital} --out $out";

  sky_view =
    run "sky_view.jpg"
      {
        description = "The star, as a telescope and as Gaia sees it";
        longDescription = "The star's field from Pan-STARRS, 6 arcmin across, beside twelve of the small windows Gaia recorded around it over five years, at their true shape.";
        astra.type = "figure";
      }
      "python ${
        code [
          ./src/plot_sky_view.py
          style
          ./src/gaia_io.py
        ]
      }/src/plot_sky_view.py --field ${self.star_field} --windows ${self.star_windows} --positions ${self.star_positions} --out $out";

  wobble =
    run "wobble.png"
      {
        description = "The star's orbit on the sky";
        longDescription = "The star's orbit on the sky, once its drift and parallax are taken away, with each of Gaia's passes drawn as a line across its scan, and the part of the orbit Gaia covered.";
        astra.type = "figure";
      }
      "python ${
        code [
          ./src/plot_wobble.py
          style
          ./src/gaia_io.py
          ./src/orbit.py
        ]
      }/src/plot_wobble.py --positions ${self.star_positions} --fit ${results.baseline.orbit_fit} --out $out";

  mass_gap =
    run "mass_gap.png"
      {
        description = "Is it in the mass gap?";
        longDescription = "The companion's mass from Gaia's data: DR4's binary mass for it, and ours by each distance, against the pair-instability gap and Gaia BH3, among DR4's other black holes.";
        astra.type = "figure";
      }
      "python ${
        code [
          ./src/plot_mass_gap.py
          style
        ]
      }/src/plot_mass_gap.py --black-holes ${self.dr4_black_holes} --candidates ${results.baseline.search.candidates} --row uncalibrated=${mass.uncalibrated} --row calibrated=${mass.calibrated} --row orbital=${mass.orbital} --out $out";

  orbit_animation =
    run "orbit_animation.gif"
      {
        description = "The orbit, animated";
        longDescription = "The red giant and its dark companion circling their centre of mass, face-on and to scale against the orbits of Jupiter and Saturn, with the masses and distance of the route named in its title: one period in 96 frames.";
        astra.type = "figure";
      }
      "python ${
        code [
          ./src/animate_orbit.py
          style
          ./src/orbit.py
        ]
      }/src/animate_orbit.py --fit ${self.orbit_fit} --mass ${self.companion_mass} --out $out";

  orbit_parameters =
    run "orbit_parameters.csv"
      {
        description = "The star's orbit, in numbers";
        longDescription = "The fitted orbit, one parameter per row: period, eccentricity, the orbit's angular size, inclination, velocity amplitude and the two parallaxes, each with its median, 1σ range, and that range's half-width as a percentage.";
        astra.type = "table";
      }
      "python ${code [ ./src/table_orbit.py ]}/src/table_orbit.py --fit ${results.baseline.orbit_fit} --out $out";

  masses =
    run "masses.csv"
      {
        description = "The companion's mass, by route";
        longDescription = "One row per distance (orbital: the orbit's own; calibrated: Gaia's parallax with its zero-point correction; uncalibrated: at face value): the parallax and distance, the visible star's mass, the companion's mass with its 1σ range, how far the distance is from the orbit's own in sigma, and the chance, in per cent, that the companion is heavier than Gaia BH3.";
        astra.type = "table";
      }
      "python ${code [ ./src/table_masses.py ]}/src/table_masses.py --distances ${self.distances} --row orbital=${mass.orbital} --row calibrated=${mass.calibrated} --row uncalibrated=${mass.uncalibrated} --out $out";

  ground_comparison =
    run "ground_comparison.png"
      {
        description = "With ground-based velocities";
        longDescription = "Our orbit's period and the companion's mass, from Gaia's measurements with the orbit's own distance, beside DR4's black-hole catalogue, which added ground-based radial velocities: the same values, far more precisely, against Gaia BH3 and the gap's edge.";
        astra.type = "figure";
      }
      "python ${
        code [
          ./src/plot_ground_comparison.py
          style
        ]
      }/src/plot_ground_comparison.py --fit ${results.baseline.orbit_fit} --mass ${mass.orbital} --black-holes ${self.dr4_black_holes} --out $out";
})
