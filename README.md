# astra-nix, as Nix modules

A spike, 2026-12-04. The question: could plain Nix, plus a schema that everyone
follows, record a research analysis the way ASTRA and lc do, so that anyone
can rebuild its results, check them, and build their own research on them?

```
astra/          the standard: the schema (schema.nix), mkFlake (lib.nix), the field reference (options.md)
iris/           an analysis written to it: RFC 0004's iris pipeline, two stages in their own files
knn/            someone else's analysis, built on iris
gaia/           a real analysis: the Gaia DR4 black hole, ported from its lc project
cache-demo.sh   iris and knn publish to a binary cache, and empty stores use it
```

Short answer: yes, and Nix does most of the work. The schema is about 300
lines of option declarations, mostly descriptions. The library is about 820
lines, of which 240 check the rules. The environment, the runner, the
sandbox, and keeping and sharing results (a binary cache) are all Nix's.
What it costs is mostly that everyone needs Nix (see the end).

## What an analysis looks like

Everything is in `flake.nix`. A sub-analysis can go in a file of its own.

```nix
outputs = inputs: inputs.astra.lib.mkFlake { inherit inputs; } {
  description = "Classify Iris flowers from learned features, under two specifications.";
  environment = pkgs: [ (pkgs.python3.withPackages (ps: [ ps.numpy ps.scikit-learn ])) ];

  data.measurements.source = ./data/iris.csv;

  decisions.test_split.options = { twenty_pct = { }; thirty_pct = { }; };

  analyses.classification = {
    imports = [ ./classification ];               # a sub-analysis, in its own file
    data.features.from = "feature_extraction.features";
    data.split.from = "split";                    # its data, bound here
  };

  outputs.split = {
    type = "data";
    format = "json";
    inputs.measurements = "measurements";
    decisions = [ "test_split" "random_seed" ];
    command = { inputs, decisions, ... }:
      "python ${./src/split.py} --data ${inputs.measurements} --test ${decisions.test_split} … --out $out";
  };

  universes.baseline.decisions = { test_split = "twenty_pct"; "classification.classifier" = "logistic"; … };
  universes.mlp_svm = { derivedFrom = "baseline"; decisions."classification.classifier" = "svm"; … };

  findings.specifications_agree = {
    claim = "…";
    evidence = [ { artifact = "comparison"; } ];
  };
};
```

The vocabulary is ASTRA's, with two changes. The analysis's `inputs` are
`data`, because the flake's own `inputs` sits a few lines above them. And
placeholders became Nix interpolation: a recipe is a function from
`{ inputs, decisions, pkgs }` to a shell script. Addresses
(`classification.accuracy#baseline`) are ASTRA's.

## The standard

It has three parts.

1. **The schema** (`astra/schema.nix`). These are Nix module options, as
   NixOS uses to describe a machine. Their types reject a wrong `type` or
   `format`, and a missing `claim`. `lib.nix` checks the rest with ASTRA's
   rule codes, and reports every broken rule at once:

   ```
   error: astra: the analysis breaks 5 rules:
     UNRESOLVED_ADDRESS: output `comparison` reads `classification.acuracy#mlp_svn`, which the analysis doesn't have
     UNRESOLVED_ADDRESS: data `classification.split` reads `splits`, which the analysis doesn't have
     MISSING_DECISION: universe `baseline` doesn't set `test_split`
     UNKNOWN_OPTION: universe `baseline` selects `logstic` for `classification.classifier`, which has no such option
     MISSING_DECISION: universe `mlp_svm` doesn't set `test_split`
   ```

   `nix build .#docs` in `astra/` renders the options as a field reference
   (`astra/options.md`), as LinkML does for ASTRA.

2. **The flake's outputs.** Every analysis has the same ones, so anyone, or
   any tool, knows where to look:

   | Output | What it is |
   |---|---|
   | `astra` | the analysis as data: `nix eval --json .#astra`, no build |
   | `legacyPackages.<sys>.results.<u>.<address>` | a result: `nix build .#results.baseline.summary` |
   | `legacyPackages.<sys>.data.<address>` | a data file |
   | `packages.<sys>.default` | every result, laid out as ASTRA's `results/<u>/<id>.<format>`, plus `astra.json` |
   | `legacyPackages.<sys>.content.<u>.<address>` | a locked result by its sha256: the same store path on every system |
   | `apps.<sys>.lock` | build every result and write each one's sha256 and size to `astra.lock.json` |
   | `apps.<sys>.publish` | copy every result, by key and by content, and the data, to a cache: `nix run .#publish -- s3://…` |
   | `checks.<sys>.lock` | every result still has the bytes in `astra.lock.json` |

3. **Reading other analyses.** A flake under `uses` is read as its
   `flake.lock` pins it: its data, its outputs with one result, and its
   results pinned to its own universes. A result it has locked is read by its
   bytes, as published, not rebuilt from its recipe: what ASTRA means by
   reading a result from a commit. Its sub-analyses can also be imported as
   your own, and run with your decisions.

## What it showed

- **Same bytes as October.** All 13 iris results have the sha256 that
  `../minimal/` locked, and `nix build --rebuild` remakes them byte for byte.
- **Built once.** `split` reads only `test_split` and `random_seed`, which
  both universes share. It is one derivation, built once, with nothing to
  infer. `comparison` reads only pinned results, so it is the same derivation
  in every universe.
- **Someone else's analysis reuses yours.** `knn` reads iris's split and
  baseline accuracy as published, imports iris's two stages, and runs them
  with its own decisions: `mlp_knn` is new, and `mlp_svm` repeats iris's. Its
  MLP features are iris's own store path, so they aren't made again. Its
  classification runs, even for `mlp_svm`, because it reads iris's split by
  its published bytes rather than by iris's recipe, which makes it another
  derivation. With iris read by recipe instead (the first version of this
  spike), the `mlp_svm` predictions and accuracy were iris's store paths too.
- **Stale means other bytes.** Adding a comment to `evaluate.py` rebuilds
  everything downstream, but `nix flake check` passes, since no bytes
  changed. Changing what it writes fails the check, and names the finding
  that cites the result:

  ```
  changed: classification.accuracy#baseline has other bytes, and findings specifications_agree cite it
  changed: classification.accuracy#mlp_svm has other bytes
  astra: once that is what you meant, run: nix run .#lock
  ```

  `comparison` and `summary` were rebuilt too, but came out with the same
  bytes, so they aren't flagged.
- **Data by URL.** With `data.measurements.source` a `pkgs.fetchurl` of
  scikit-learn 1.5.0's `iris.csv` and its hash, the check passes: same file,
  same results. A wrong hash stops the build before any recipe runs. Public
  data needs no copy in the repository, and no git-annex.

## Sharing through a cache

`cache-demo.sh` publishes iris and knn to a binary cache, which is a folder
here, laid out as an HTTP or S3 cache is, and signed with a key it makes.
Then it builds from Nix stores that start empty (`--store local?root=…`) and
know only that cache, plus nixpkgs' own:

1. **iris publishes.** `nix run .#publish -- <cache>` copies its 13 results,
   by key and by content, and its data. A result whose bytes no longer match
   the lock can't be published: its content path fails to build.
2. **A colleague builds knn on iris, from an empty store.** A dry run lists
   what runs: knn's own steps (k-NN and SVM classification, their accuracy,
   two comparisons) and its Python environment. What comes from the cache:
   iris's MLP features and plot by key, and iris's split and baseline
   accuracy by content. The toolchain comes from nixpkgs' cache (310 MiB).
3. **A reader gets knn's results, running nothing.** Once knn publishes,
   `nix build --max-jobs 0` (which forbids building anything) in the empty
   store fetches 10 paths, the results view and every knn result, and nothing
   from nixpkgs' cache, since no step runs.
4. **Anyone with the lock gets a result, without the flake or a key.**
   `nix-store --print-fixed-path sha256 <hex> comparison.json` turns the
   lock's sha256 into a store path, and a store with no trusted keys fetches
   it from the cache, since Nix checks the bytes against the path itself. The
   same result by key is refused until the reader trusts the cache's public
   key, and then it is fetched.

So the cache replaces `lc publish` and `lc fetch`, and git-annex: results are
fetched by what they're made from, or by their bytes, from wherever they
are. Readers name a cache in the flake, which Nix offers to use:

```nix
nixConfig = {
  extra-substituters = [ "https://cache.example.org" ];
  extra-trusted-public-keys = [ "cache.example.org-1:…" ];
};
```

## Gaia: a real analysis

`gaia/` is the Gaia DR4 black-hole analysis (`gaia-black-hole`, at commit
dab416e), ported from its `astra.yaml`. It has 17 outputs, a `search`
sub-analysis in `search/default.nix`, three universes, and 27 prior
insights and findings. Its decisions, universes and insights were converted
from the YAML mechanically. The recipes were written by hand.

What changed from `astra.yaml`:

- **The environment is Gaia's own `uv.lock`**, through uv2nix: the same
  versions of numpy, scipy, astropy, matplotlib and pillow, from the same
  wheels. Python is nixpkgs' 3.14.7, where lc used 3.14.8.
- **Code isn't declared as inputs.** Each recipe gets a directory of exactly
  the files it runs (`lib.fileset`), so its result changes only when they do.
  That is what the 22 `src_*` inputs did.
- **Fetches are fixed by their sha256.** The five products of the star, the
  black-hole catalogue, and the two binary-mass tables lc kept as data are
  outputs with a `hash`. They run in the sandbox with network access, and must
  give those bytes, which were lc's. The repository holds no data.
- **Past results are cited by their bytes.** The four declarations at a
  commit (`with_gsp_phot` and the others) and the search's `first_search` are
  lc commits, not flakes, so the six results they cite are evidence by
  `content`: the sha256 from their records. Had the earlier versions been
  flakes, `uses` would read them at those commits.
- **Gaia's tests are a flake check,** added beside the analysis's own with
  plain Nix (`lib.recursiveUpdate`). They read the Nix-built results, laid
  out where they expect lc's.
- **Not ported: the MyST report.** Its plugin reads `astra.yaml`; it would
  have to read `nix eval --json .#astra` instead.

What happened:

- **Every result has lc's bytes.** All 29 of lc's results, figures included
  (PNG, JPG, GIF), have the sha256 its records give, and the two binary-mass
  tables have the sha256 of lc's committed copies. `nix build --rebuild` gives
  the same bytes again. All 51 of Gaia's tests pass on the Nix results.
- **31 results, 25 of them distinct.** The search, its figure and the orbit
  fit don't depend on the one decision the universes differ in, so each is
  one derivation in all three universes, made once. lc ran each three times.
- **Seven of the eight fetches got lc's exact bytes from the archives**, from
  inside the sandbox: the two TAP queries, the catalogue rows, velocities, CCD
  windows, Pan-STARRS field and black-hole catalogue. The positions fetch
  failed: Gaia's DataLink server reset the connection eight times. Since the
  result is fixed by its hash, lc's copy stood in: `nix-store --add-fixed
  sha256 results/star_positions.csv` gives exactly the path the fetch would
  have made, and Nix checks the bytes. The same goes for any cache that holds
  them: once published, the data no longer needs the archive.
- **Two problems in the library, now fixed.** Nix gives a build a `HOME`
  that doesn't exist, and matplotlib needs one to write its cache: every
  recipe now gets a scratch home. And nixpkgs' list of variables a fetch
  takes from outside (`lib.fetchers.proxyImpureEnvVars`) includes
  `NIX_SSL_CERT_FILE`, so the daemon's path replaced the recipe's, and HTTPS
  failed inside the sandbox. The archive code's patient retries hid each
  failure for about 20 minutes.

## What maps to what

| ASTRA / lc | Here |
|---|---|
| `astra.yaml` | the attribute set given to `mkFlake`, in `flake.nix` |
| sub-analysis | the same options under `analyses`, usually `imports = [ ./stage ]` |
| a sub-analysis reads its parent | its data and decisions are bound with `from` by the analysis that declares it (new) |
| declared at a commit (`url`, `commit`) | a flake under `uses`, pinned by `flake.lock` |
| input | `data`: a path in the flake, or a fetch with a hash (`pkgs.fetchurl`) |
| recipe, placeholders | `command`, a Nix function; code comes in as Nix paths |
| environment (`uv.lock`, container image) | the pinned nixpkgs: the whole system, not only Python |
| runner (`lc materialize`) | `nix build` |
| `UNDECLARED_READ`, `CODE_OUTSIDE_ANALYSIS`, `UNCOMMITTED_CHANGES` | the build sandbox: a recipe sees only what it names |
| results in git or git-annex | the Nix store, and a binary cache |
| `lc publish`, `lc fetch` | `nix run .#publish -- <cache>`, and Nix fetching from it |
| a result from a commit, read through its record | a result under `uses`, read by its locked sha256 |
| record | the derivation (`nix derivation show`), plus the lock's sha256 |
| checker, `stale` | `nix flake check`: other bytes than the lock's |
| stale evidence | the check names the findings citing a changed result |
| result per universe, or one result | the same rule, worked out for the description; Nix needs none of it to build |

## What Nix gives that ASTRA and lc don't

- **The environment is the whole system.** Python, its packages, libc and
  every tool are fixed by one nixpkgs commit, and rebuilt from it. There's no
  image to store, and recreating an environment, which `UNRECREATABLE_ENVIRONMENT`
  asks of a runner, is what Nix does.
- **The sandbox enforces what rc3 can only recommend.** A recipe can't read
  an undeclared file, or use the network, because it isn't there. In rc3
  these rules are SHOULDs, and a runner MAY enforce them.
- **Sharing is built in.** A result is found by what it's made from, so any
  cache that has it can serve it. Another analysis that makes the same thing
  gets it for free, as `knn` did with iris's features. A locked result is
  also found by its bytes, from any cache, trusted or not, on any system.
- **Code is part of what a result is.** A result's store path covers its
  scripts, its packages and the whole environment, so changing any of them
  makes another result. ASTRA records the code, through the commit, but
  doesn't compare it, so an edit shows only once a rerun gives other bytes.
  How much an edit reruns is up to how code comes in: a script by its path
  (`${./src/extract.py}`) reruns only what uses that file, and a derivation
  for a code package reruns what uses the package. The lock check flags only
  changed bytes, so a finding goes stale only if its evidence really changed.
  Content-addressed derivations (`../ca/`) would also stop the rebuild after
  a step that gives the same bytes, but they are experimental.
- **Research on someone else's analysis.** rc3 forbids setting decisions
  through a commit, so the way to give a remote other decisions is to fork
  it. Here you import its sub-analyses and set their decisions. Your results
  and theirs can't be confused: where your decisions match theirs, they are
  literally the same store paths, and where they differ, different ones.
- **Parameterised sub-analyses.** A sub-analysis can leave its data and
  decisions open for whoever declares it to bind. `knn` binds iris's
  feature extraction to iris's data, read through `uses`.

## What it costs

- **Everyone needs Nix.** That means readers who only want to look, and
  clusters, where Nix without root is awkward. ASTRA's files can be read with
  a YAML parser, and run by any runner. Here, reading the description takes
  `nix eval`, or a committed `astra.json`. A JSON Schema could be generated
  from the options, but isn't.
- **Someone hosts the cache.** As lc's store (LFS, or git-annex on a
  cluster) needs someone to host it. Results don't show on GitHub, though the
  view could be published as a site.
- **Trusting a cache by key takes setup.** A reader adds its public key, and
  on a shared machine Nix ignores a flake's cache unless an admin allows it.
  Reading by content needs no key, but still needs the cache allowed.
- **Results depend on the system.** A Mac computes other derivations than
  Linux, so it finds nothing by key in a Linux cache, and would rebuild with
  perhaps other bytes. By content, it gets the Linux bytes. Rebuilding where
  no cache has them fails loudly if the bytes differ, rather than silently.
- **Recipes are builds.** They run with no network, no GPU by default and no
  scheduler. Long cluster jobs (lc's Slurm) don't fit the build model well,
  and a failed build has no checkpoint to resume from.
- **A fetch is fixed by its bytes.** If an archive reprocesses its data,
  the fetch fails until someone accepts the new hash, which is right for an
  analysis of those bytes, but rebuilding then needs a copy: a cache, or the
  author's. If the archive goes, the cache is the archive.
- **Not covered:** switches (a Nix `if` on a decision would do, but the
  description couldn't show the cases), stand-ins, multiverses, reports
  (MyST), and anything but x86_64-linux.

Gotchas found on the way:

- A sub-analysis imported from another flake can't see that flake's inputs.
- Pins inside a reused part resolve at the reusing analysis's top. So `knn`
  can reuse iris's stages, but not iris's top analysis, whose `comparison`
  pins iris's universes.

## Running it

### On Linux without Nix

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
nix build          # every result, in result/results/ as in Gaia's lc project
nix flake check    # the rules, the bytes against astra.lock.json, and Gaia's 51 tests
```

The first build downloads Python and Gaia's packages, already built, from
cache.nixos.org and PyPI. It fetches the data from Gaia's archive, then runs
the recipes. In a clean Debian container on 2026-12-05, installing Nix took
30 seconds, `nix build` 3 minutes and `nix flake check` 1.5 minutes, with
lc's copies standing in for DataLink (below). With iris and knn, `/nix` held
3 GB. If a fetch fails, run `nix build` again: Nix keeps what it has already
made. `nix flake check` fails if any result's bytes differ from those in
`astra.lock.json`, so if it passes, you have the same results.

Gaia's data server (DataLink), which gives the star's positions, velocities
and CCD windows, sometimes resets every connection, as it did on 2026-12-04
and 2026-12-05. A fetch then retries for about 20 minutes and fails, and
what needs it waits until DataLink is back. lc's copies can stand in. They
are in `gaia-black-hole`'s repository, two of them in git-annex, whose
content is in the repository's Git LFS store:

```bash
git clone https://github.com/tomcharnock-lightcone/gaia-black-hole
cd gaia-black-hole && git checkout dab416e
nix shell nixpkgs#git-annex -c git annex get --from origin results/star_positions.csv results/star_windows.vot
nix-store --add-fixed sha256 results/star_positions.csv results/star_velocities.csv results/star_windows.vot
```

A file is added under its own sha256, so it stands in for the fetch only if
it has exactly the bytes the flake asks for. Anything else, such as the
annex's pointer file that GitHub shows in place of the content, lands at
another path and Nix ignores it. A binary cache holding the results would
do the same for every fetch, with no second repository.

To build the results without cloning,
`nix build 'github:tomcharnock-lightcone/astra-nix?dir=gaia'` builds the same
derivations.

Without root, as on a cluster, an admin can install Nix once for all users.
[nix-portable](https://github.com/DavHau/nix-portable) runs Nix as a single
file without root, but wasn't tried here.

### In the repository

This folder is one git repository, and the three flakes reach each other by
relative paths (`path:../astra`, `path:../iris`). Nix reads a flake in a git
repository as its tracked files, so `git add` a new file before building.

```bash
cd iris
nix eval --json .#astra                                       # the analysis as data
nix build                                                     # every result; result/ is the view
nix build .#results.baseline.summary                          # one result
nix run .#lock                                                # write astra.lock.json
nix flake check                                               # rules, and the lock
nix build --rebuild .#results.mlp_svm.feature_extraction.features   # same bytes again?
nix derivation show .#results.baseline.summary                # how it was made

cd ../knn && nix build                                        # builds only what iris hasn't
cd ../gaia && nix build && nix flake check                    # fetches from Gaia's archive; runs the tests
cd ../astra && nix build .#docs                               # the field reference

cd .. && ./cache-demo.sh                                      # the cache demo, in .demo/
```

A change in `astra/` or `iris/` reaches the flakes that use them without a
`nix flake update`: a relative input is part of the same repository, so
`flake.lock` doesn't pin it separately.
