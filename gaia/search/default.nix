# The search: heavy, dark companions in Gaia DR4. Which of Gaia DR4's binary
# stars hold a companion that is too heavy to be a neutron star and too dark
# to be an ordinary star? From DR4's binary masses, keep those that pass
# three cuts, each a decision backed by the literature or by what an earlier
# version of the search found, and list them heaviest first.
{
  lib,
  pkgs,
  env,
  universe,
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

  # A query of fetch_binaries.py: an asynchronous TAP job, which polls, so it
  # is Gaia's code rather than fetchurl. It runs as a fixed-output derivation,
  # with network access, and must give these bytes: lc's committed copies.
  query =
    name: table: hash: meta:
    pkgs.runCommand "${name}.csv" {
      nativeBuildInputs = [ env ];
      inherit meta;
      outputHashMode = "flat";
      outputHashAlgo = "sha256";
      outputHash = hash;
      # As nixpkgs' fetchers do: certificates, and proxies from outside, but
      # not the daemon's NIX_SSL_CERT_FILE, whose path isn't in the sandbox.
      NIX_SSL_CERT_FILE = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
      SSL_CERT_FILE = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
      impureEnvVars = builtins.filter (v: v != "NIX_SSL_CERT_FILE") lib.fetchers.proxyImpureEnvVars;
    } ''
      cd ${
        code [
          ./src/gaia_archive.py
          ./src/fetch_binaries.py
        ]
      }/src
      python -c 'import sys; from fetch_binaries import ${table} as q; from gaia_archive import tap_query; tap_query(q, sys.argv[1])' $TMPDIR/fetched
      cp $TMPDIR/fetched $out
    '';
in
rec {
  binary_masses = query "binary_masses" "BINARY_MASSES" "sha256-Rc0Qctaq9OqZMHqim45z8Hk4Kt02kX1Zlpsfa68cJ7Y=" {
    description = "Gaia DR4 binary masses (companion above 1 M☉)";
    longDescription = "The 43,139 binaries in Gaia DR4's nss_masses whose unseen companion's 1σ range lies above 1 M☉, with both masses and the companion's flux ratio. A broad slice: the analysis makes its own cuts.";
    astra.type = "data";
  };
  binary_mass_counts = query "binary_mass_counts" "BINARY_MASS_COUNTS" "sha256-klgocDW6lRH+DXb6dmPblDQvJLFmQ+GV3alEjX0JurE=" {
    description = "All Gaia DR4 binary masses, binned";
    longDescription = "All 558,610 binaries in nss_masses with both masses, counted in bins of 0.05 dex, to show where the heavy companions sit among them.";
    astra.type = "data";
  };

  candidates =
    pkgs.runCommand "candidates.csv"
      {
        nativeBuildInputs = [ env ];
        meta = {
          description = "Heavy, dark companions";
          longDescription = "The binaries whose unseen companion passes the cuts, heaviest first, with Gaia's masses and flux ratio for each.";
          astra.type = "table";
        };
      }
      "python ${
        code [
          ./src/select_candidates.py
          ./src/cuts.py
        ]
      }/src/select_candidates.py --binaries ${binary_masses} --heavy-cut ${universe.heavy_cut} --dark-cut ${universe.dark_cut} --darkness-evidence ${universe.darkness_evidence} --out $out";
}
