# An ASTRA project reimagined in Nix

ASTRA records a research analysis: the decisions it makes, the universes of
choices they open, the results each universe gives, and what the analysis
finds in them, so that someone else can rebuild it and build on it. This
repository writes such projects as Nix flakes. Results are ordinary Nix
derivations, and one module adds what Nix has no words for: decisions,
universes, insights and findings.

To run the projects, see [Running it on Linux](#running-it-on-linux).

- [Why Nix can do this](#why-nix-can-do-this)
- [The implementation](#the-implementation)
- [The projects](#the-projects)
- [Running it on Linux](#running-it-on-linux)

```
astra/          the module (module.nix), its specification (SPEC.md) and field reference (options.md)
iris/           RFC 0004's iris pipeline: two stages, two universes
knn/            someone else's project, built on iris
gaia/           the Gaia DR4 black hole, ported from its lc project
cache-demo.sh   iris and knn share their results through a binary cache
```

## Why Nix can do this

ASTRA rests on a few ideas. Each has a counterpart in Nix, except the last.

**A result is defined by how it is made.** ASTRA declares, for each output,
the command that makes it, what it reads, the code it runs and the
environment it runs in, so that it can be made again. In Nix that is a
derivation. It names everything it reads, and its build runs in a sandbox
that holds nothing else, so what a result is declared to depend on is what
it really depends on. An undeclared file, a file git doesn't track, or the
network isn't there to be read. A download is the one exception: a
fixed-output derivation reaches the network, and must return the bytes whose
hash it states.

**Every result has a provenance.** ASTRA keeps a record of each run. In Nix
the derivation is the record (`nix derivation show`), and a result's place in
the store is a hash of it: change a script, a file, a package or a decision,
and the result is another one. Nothing goes stale unnoticed, and what didn't
change isn't made again. `flake.lock` pins every input, nixpkgs and other
projects alike, to a commit and a hash.

**The environment is part of the analysis.** ASTRA records a `uv.lock` or a
container image. In Nix one nixpkgs commit fixes Python, its packages, libc
and every tool, and Nix builds them from it, or fetches them already built.

**Decisions open universes.** ASTRA makes each analytic choice explicit: its
options, why each is kept or ruled out, and the universes, each a selection
of one option per decision. In Nix a universe is the set of arguments the
analysis is built with: evaluating the project's Nix files once per universe
gives that universe's results. A result that reads no decision on which the
universes differ gets the same arguments in each, so it is the same
derivation, made once. ASTRA's distinction between a result per universe and
a single result comes out of Nix, rather than from a rule.

**Analyses build on analyses.** ASTRA composes sub-analyses, and reads other
projects at a commit. In Nix a sub-analysis is a file holding a function,
called with what it reads; another project is a flake input, pinned by
`flake.lock`. Its results are Nix values, and its files can be run with
other decisions. Where those match its own, the results are the same store
paths.

**Results are shared.** ASTRA's tools keep results in git, git-annex or LFS,
and fetch them. Nix finds a result by what it is made from, so any binary
cache that holds it can serve it: `nix build` fetches what has been built
already, and runs only the rest.

**Claims rest on evidence.** ASTRA's insights and findings cite results and
publications as evidence. Nix has nothing for this, nor for the decisions and
universes themselves. That is what the module adds.

Much of what ASTRA has to specify, because YAML can only hold data, Nix has
as a language and a build system: references in place of addresses,
interpolation in place of placeholders, functions and imports for
composition, input pinning, and the build itself. The whole mapping is in
[the specification](astra/SPEC.md#what-maps-to-what).

So Nix is the validator, the checker and the runner. Evaluating a project
validates it: the module's types reject a malformed decision or finding, and
its rules a universe that selects what it can't. `nix flake check` checks it:
the rules, and every result, built. `nix build` runs it, or fetches what a
cache already holds.

## The implementation

`astra/module.nix` is the one module, about 360 lines: 200 declare its
options, mostly in their descriptions, and 160 check the rules. A
project gives it:

- `decisions`, each with its rationale and its options, the options ruled
  out and why, and the prior insights behind them, and under `analyses` the
  decisions of each sub-analysis;
- `universes`, each a selection of an option for every decision, perhaps
  derived from another universe;
- `priorInsights` and `findings`, with their evidence;
- `results`: for each universe, its derivations, made from
  `config.selected.<universe>`, the selections the module hands back once
  it has checked them.

The module gives back `checks`, for the flake's `checks`: one that keeps
every rule, and every result, so that `nix flake check` builds them all.
[The specification](astra/SPEC.md) says how a project is laid out, what a
result's `meta` holds, and what each rule checks. The field reference,
[options.md](astra/options.md), is generated from the options
(`nix build ./astra#docs`), as NixOS documents its own.

Here is iris, abridged. The module is evaluated with plain
`lib.evalModules`:

```nix
project = system: (lib.evalModules {
  specialArgs.pkgs = inputs.nixpkgs.legacyPackages.${system};
  modules = [ inputs.astra.modules.default ({ config, pkgs, ... }: {
    decisions.test_split = {
      description = "The share of samples held out to test the classifier.";
      options = { twenty_pct.description = "20%"; thirty_pct.description = "30%"; };
    };
    analyses.classification.imports = [ ./classification/decisions.nix ];

    universes.baseline.decisions = { test_split = "twenty_pct"; classification.classifier = "logistic"; … };
    universes.mlp_svm = { derivedFrom = "baseline"; decisions.classification.classifier = "svm"; … };

    results = lib.mapAttrs (_: analysis pkgs config.results) config.selected;

    findings.specifications_agree = {
      claim = "The MLP-encoder and SVM specification classifies as well as the PCA and logistic baseline.";
      evidence = [ { result = config.results.baseline.comparison; } ];
    };
  }) ];
}).config;

legacyPackages = lib.genAttrs systems (system: (project system).results);
checks = lib.genAttrs systems (system: (project system).checks);
```

A result is a derivation like any other, given a universe's selections:

```nix
split = pkgs.runCommand "split.json" {
  nativeBuildInputs = [ python ];
  meta = {
    description = "Training and test indices, stratified by species";
    astra.type = "data";
  };
} "python ${./src/split.py} --data ${measurements} --test ${universe.test_split} --seed ${universe.random_seed} --out $out";
```

A universe that breaks the rules stops the build, and every broken rule is
listed at once:

```
error: astra: the project breaks 5 rules:
  UNKNOWN_OPTION: universe `baseline` selects `logstic` for `classification.classifier`, which has no such option
  UNKNOWN_DERIVED_FROM: universe `mlp_svm` derives from `basline`, which isn't a universe
  MISSING_DECISION: universe `mlp_svm` doesn't select an option for `test_split`
  MISSING_DECISION: universe `mlp_svm` doesn't select an option for `feature_extraction.method`
  MISSING_DECISION: universe `mlp_svm` doesn't select an option for `feature_extraction.n_components`
```

Everything else is Nix's. `nix build .#baseline.summary` builds a result,
`nix build --rebuild` makes it again and checks the bytes are the same,
`nix derivation show` gives its record, and `nix copy` puts results in a
binary cache.

## The projects

### iris

RFC 0004's iris pipeline. A feature extraction and a classification, each in
its own directory, with its decisions in `decisions.nix` and its results in
`default.nix`; a split, a summary, and a comparison that reads both
universes. The universes are `baseline`, PCA features and logistic
regression, and `mlp_svm`, an MLP encoder and a support vector machine. All
13 results have the bytes of iris's lc run in October.

### knn

Someone else's project, built on iris. iris is a flake input: knn runs iris's
two stages with its own universes, k-NN on MLP-encoder features, on iris's
measurements and baseline split, and compares the accuracy with iris's
baseline. Its `mlp_svm` universe is iris's own, so those results are iris's
store paths, and nothing is made again.

### gaia

The Gaia DR4 black-hole analysis, ported from its lc project
(`gaia-black-hole` at commit dab416e). It has 18 results and a `search`
sub-analysis with 3, in three universes that differ in the star's distance,
with 17 prior insights and 10 findings. Every result has the sha256 that lc's
records give.

- **The environment is Gaia's own `uv.lock`,** through uv2nix: the same
  versions of numpy, scipy, astropy, matplotlib and pillow, from the same
  wheels. Python is nixpkgs' 3.14.7, where lc used 3.14.8.
- **Each result runs exactly the files it needs** (`lib.fileset`), so
  editing one script makes again only what runs it.
- **The data are downloads.** Six are `pkgs.fetchurl`: the star's catalogue
  row, positions, velocities and CCD windows, a Pan-STARRS image of its
  field, and DR4's black-hole catalogue. The two binary-mass tables are
  asynchronous queries of Gaia's archive, which poll, so they are Gaia's own
  code, run as fixed-output derivations. Each must give lc's bytes, and the
  repository holds no data. Five of the six fetchurl downloads were made again
  with fetchurl and gave lc's bytes; Gaia's DataLink server kept resetting the
  sixth.
- **The star is stated in `star.nix`,** because a URL is fixed before
  anything is built. A check confirms that the search's first candidate and
  the star's catalogue row agree with it.
- **63 results, 25 of them distinct.** The search, the downloads, the orbit
  fit and the results read from other universes are the same derivation in
  all three universes.
- **Gaia's 45 tests are a flake check,** run on the results laid out where
  they look for lc's.
- **Earlier versions of the analysis,** which were lc commits rather than
  flakes, are cited by the sha256 of their results.
- Not ported: the MyST report.

### The cache demo

`cache-demo.sh` copies iris's results to a signed binary cache, a folder laid
out as an HTTP or S3 cache is. A reader with an empty Nix store then asks
what knn would run: only knn's own stages, as iris's results come from the
cache. Once knn has copied its results too, the reader fetches them all and
builds nothing (`--max-jobs 0`).

## Running it on Linux

### Without Nix

Install Nix, which needs `sudo` once and keeps everything in `/nix`, and turn
on flakes:

```bash
curl --proto '=https' --tlsv1.2 -L https://nixos.org/nix/install | sh -s -- --daemon
mkdir -p ~/.config/nix
echo "experimental-features = nix-command flakes" >> ~/.config/nix/nix.conf
```

`--daemon` is what nixos.org recommends on a machine running systemd.
Without systemd, in a container for instance, `--no-daemon` installs Nix for
one user. Then, in a new shell:

```bash
git clone https://github.com/tomcharnock-lightcone/astra-nix
cd astra-nix/gaia
nix flake check                        # the rules, every result, the star check and Gaia's tests
nix build .#baseline.companion_mass    # one result, at ./result
```

The first check downloads Python and Gaia's packages, already built, from
cache.nixos.org and PyPI, downloads the data from Gaia's archive and CDS, and
then makes every result. In a clean Debian container on 2026-12-05,
installing Nix took 20 seconds and Gaia's `nix flake check` a little over 3
minutes, with its eight downloads added from copies rather than fetched;
iris's and knn's took half a minute more, and `/nix` then held 3 GB. If a
download fails, run the check again: Nix keeps what it has already made.

Gaia's data server (DataLink), which gives the star's positions, velocities
and CCD windows, sometimes resets every connection, as it did on 2026-12-04
and 2026-12-05. A download then fails, and what needs it waits until DataLink
is back. lc's copies can stand in. They are in `gaia-black-hole`'s
repository, two of them in git-annex, whose content is in the repository's
Git LFS store:

```bash
git clone https://github.com/tomcharnock-lightcone/gaia-black-hole
cd gaia-black-hole && git checkout dab416e
nix shell nixpkgs#git-annex -c git annex get --from origin results/star_positions.csv results/star_windows.vot
nix-store --add-fixed sha256 results/star_positions.csv results/star_velocities.csv results/star_windows.vot
```

A file is added under its own sha256, so it stands in for the download only
if it has exactly the bytes the flake asks for. Anything else, such as the
annex's pointer file that GitHub shows in place of the content, lands at
another path and Nix ignores it. A binary cache holding the results would do
the same for every download.

Without root, as on a cluster, an admin can install Nix once for all users.
[nix-portable](https://github.com/DavHau/nix-portable) runs Nix as a single
file without root, but wasn't tried here.

### In the repository

This folder is one git repository, and the flakes reach each other by
relative paths (`path:../astra`, `path:../iris`). Nix reads a flake in a git
repository as its tracked files, so `git add` a new file before building.

```bash
cd iris
nix flake check                                             # the rules, and every result
nix build .#baseline.summary                                # one result
nix build --rebuild .#mlp_svm.feature_extraction.features   # the same bytes again?
nix derivation show .#baseline.summary                      # how it was made

cd ../knn && nix flake check                                # builds only what iris hasn't
cd ../gaia && nix flake check                               # downloads from the archives; runs the tests
cd ../astra && nix build .#docs                             # the field reference

cd .. && ./cache-demo.sh                                    # the cache demo, in .demo/
```

A change in `astra/` or `iris/` reaches the flakes that use them without a
`nix flake update`: a relative input is part of the same repository, so
`flake.lock` doesn't pin it separately.
