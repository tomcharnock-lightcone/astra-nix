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
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];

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
      env =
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

      project =
        system:
        (lib.evalModules {
          specialArgs.pkgs = inputs.nixpkgs.legacyPackages.${system};
          modules = [
            inputs.astra.modules.default
            ./universes.nix
            ./insights.nix
            (
              { config, pkgs, ... }:
              {
                description = "Gaia DR4 estimates the masses of over half a million binary stars. Searching them for visible stars that orbit something heavy and dark, the heaviest companion belongs to a red giant, Gaia DR4 4144158418573343744, which DR4's binary masses put at 48 M☉ (1σ range 39–60 M☉): inside the pair-instability mass gap, where no star should leave a black hole. We weigh it ourselves from Gaia's position measurements and radial velocities. Gaia's parallax zero-point decides how far towards the gap it lies: uncorrected, the companion has 53.3 (38.0–72.4) M☉, in the gap; corrected, 34.5 (24.8–46.3) M☉; by the orbit's own distance, which needs no parallax and leans towards the correction, 38.7 (32.2–47.9) M☉, below the gap's edge. It is likely the most massive stellar black hole known in the Milky Way, though Gaia's five years, less than one orbit, cannot place it firmly against the gap's edge.";

                results = lib.mapAttrs (
                  _: universe:
                  import ./analysis.nix {
                    inherit lib pkgs universe;
                    env = env pkgs { };
                    results = config.results;
                  }
                ) config.selected;
              }
            )
          ];
        }).config;
    in
    {
      legacyPackages = lib.genAttrs systems (system: (project system).results);

      checks = lib.genAttrs systems (
        system:
        let
          pkgs = inputs.nixpkgs.legacyPackages.${system};
          config = project system;
          r = config.results.baseline;
          star = import ./star.nix;
        in
        config.checks
        // {
          # The star stated in star.nix is the search's first candidate, at
          # the position its catalogue row gives.
          star = pkgs.runCommand "star" { } ''
            first=$(sed -n 2p ${r.search.candidates} | cut -d, -f2)
            row=$(sed -n 2p ${r.star_catalogue} | cut -d, -f1-3)
            [ "$first" = ${star.source_id} ] || { echo "the search's first candidate is $first, not ${star.source_id}"; exit 1; }
            [ "$row" = ${star.source_id},${star.ra},${star.dec} ] || { echo "the catalogue row starts $row, not ${star.source_id},${star.ra},${star.dec}"; exit 1; }
            touch $out
          '';

          # Gaia's own tests, on the results laid out where they look for
          # lc's.
          tests =
            pkgs.runCommand "tests"
              {
                nativeBuildInputs = [ (env pkgs { pytest = [ ]; }) ];
                PYTHONDONTWRITEBYTECODE = 1;
              }
              ''
                export HOME=$TMPDIR
                cp -r ${
                  lib.fileset.toSource {
                    root = ./.;
                    fileset = lib.fileset.unions [
                      ./src
                      ./search/src
                      ./tests
                    ];
                  }
                } root
                chmod -R u+w root
                mkdir -p root/results/{baseline,calibrated_parallax,face_value_parallax} root/search/results/baseline root/search/data/gaia
                ln -s ${config.results.calibrated_parallax.companion_mass} root/results/calibrated_parallax/companion_mass.json
                ln -s ${config.results.face_value_parallax.companion_mass} root/results/face_value_parallax/companion_mass.json
                ln -s ${r.star_catalogue} root/results/star_catalogue.csv
                ln -s ${r.star_positions} root/results/star_positions.csv
                ln -s ${r.star_velocities} root/results/star_velocities.csv
                ln -s ${r.star_windows} root/results/star_windows.vot
                ln -s ${r.star_field} root/results/star_field.jpg
                ln -s ${r.dr4_black_holes} root/results/dr4_black_holes.csv
                ln -s ${r.orbit_fit} root/results/baseline/orbit_fit.json
                ln -s ${r.companion_mass} root/results/baseline/companion_mass.json
                ln -s ${r.search.candidates} root/search/results/baseline/candidates.csv
                ln -s ${r.search.binary_masses} root/search/data/gaia/binary_masses.csv
                ln -s ${r.search.binary_mass_counts} root/search/data/gaia/binary_mass_counts.csv
                cd root
                pytest -q -p no:cacheprovider
                touch $out
              '';
        }
      );
    };
}
