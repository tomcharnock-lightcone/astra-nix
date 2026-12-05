# An ASTRA project in Nix: the specification

A project is a Nix flake. Everything that builds is plain Nix. What Nix has
no words for (decisions, universes, insights and findings) is one module,
`module.nix`, whose options are listed in [options.md](options.md). This
page says how the two fit together.

## What maps to what

| ASTRA | Nix |
|---|---|
| project | a flake, in a git repository |
| result | a derivation: `runCommand`, `mkDerivation`, `fetchurl`, or any other |
| how a result is made, its placeholders | the derivation; values come in by interpolation |
| a result's inputs, its code | what the derivation interpolates: other results, files, store paths |
| environment | the derivation's build inputs, from the pinned nixpkgs |
| a fetch fixed by its bytes | a fixed-output derivation: `fetchurl`, or `outputHash` |
| a result's description, type, licence | `meta.description`, `meta.longDescription`, `meta.astra.type`, `meta.license` |
| format | the extension in the derivation's name (`candidates.csv`) |
| address | an attribute path: `search.candidates` |
| decision, option | the module's `decisions` |
| universe | the module's `universes`; its selections are the arguments the project's Nix files are given |
| derived from | `universes.<u>.derivedFrom` |
| a result read from another universe | `results.<u>.<path>` |
| result per universe, or one result | Nix's: a result given the same arguments in two universes is the same derivation |
| sub-analysis | a directory: its decisions as a module, its results as a function |
| sub-analysis's data and decisions bound by its parent | the arguments its function is called with |
| another project, at a commit | a flake input, pinned by `flake.lock` |
| prior insight, finding, evidence | the module's `priorInsights` and `findings`; evidence cites a result as a Nix value |
| record | the derivation: `nix derivation show` |
| lock, staleness | `flake.lock` pins every input, and a result's path changes with anything it is made from |
| validator | evaluating the flake: the module's option types, and its rules |
| checker | `nix flake check`: the rules, and every result, built |
| runner | `nix build` |
| undeclared reads, code outside the analysis | impossible: the sandbox holds only what a derivation names, and a flake is its git-tracked files |
| uncommitted changes | built, with a warning (`Git tree is dirty`); the derivation holds exactly the content that ran |
| storage, publishing, fetching | the Nix store, and a binary cache (`nix copy`) |

## A project

```
flake.nix          inputs (nixpkgs, astra, other projects); outputs
universes.nix      decisions and universes (a module); may be in flake.nix
insights.nix       prior insights and findings (a module); may be in flake.nix
analysis.nix       a function from a universe's selections to its results; may be in flake.nix
<sub-analysis>/
  decisions.nix    its decisions (a module)
  default.nix      a function from its selections, and what it reads, to its results
```

The file names are conventions; only the flake's outputs below are required.

### The flake's outputs

- `legacyPackages.<system>.<universe>`: the universe's results, an attribute
  set of derivations, with a sub-analysis's results under its name. So a
  result is built with `nix build .#<universe>.<path>`.
- `checks.<system>`: the module's `checks`, and any others, such as the
  project's tests. `nix flake check` then checks the rules and builds every
  result.

### Evaluating the module

```nix
project = system: (lib.evalModules {
  specialArgs.pkgs = inputs.nixpkgs.legacyPackages.${system};
  modules = [
    inputs.astra.modules.default
    ./universes.nix
    ./insights.nix
    ({ config, pkgs, ... }: {
      results = lib.mapAttrs (_: universe: import ./analysis.nix {
        inherit lib pkgs universe;
        results = config.results;
      }) config.selected;
    })
  ];
}).config;
```

`config.selected.<universe>` holds the universe's selections, merged with
those of the universe it derives from, nested as the sub-analyses are. Each
is an option's name, as a string. Evaluating it checks the decisions and
universes, so no result can be built from a universe that breaks a rule.

The project sets `results` from them. Results that read another universe's
take `config.results`, as Nix is lazy.

### A result

Any derivation, with:

- `meta.description`: a short label (required);
- `meta.longDescription`: what it is, in a sentence or a paragraph;
- `meta.astra.type`: `metric`, `figure`, `table`, `data` or `report` (required);
- `meta.license`, where the project is published.

Its name is its file name, so `runCommand "candidates.csv"`. `meta` doesn't
change a derivation's path: describing a result never rebuilds it.

### A sub-analysis

A directory with `decisions.nix`, a module with `decisions` (and `analyses`
for its own sub-analyses), imported under the parent's
`analyses.<name>.imports`, and `default.nix`, a function returning its
results. The parent calls it with `universe.<name>`, its part of the
selections, and with whatever it reads, such as data, another result, or a
decision of the parent's. A universe selects its decisions under the same
name:

```nix
universes.baseline.decisions = {
  test_split = "twenty_pct";
  classification.classifier = "logistic";
};
```

### Another project

A flake input. Its results are `inputs.<project>.legacyPackages.<system>.<universe>.<path>`.
Its sub-analyses can be run with this project's selections by importing its
files: `import "${inputs.iris}/classification" { … }`, and
`analyses.classification.imports = [ "${inputs.iris}/classification/decisions.nix" ]`.
With `nixpkgs.follows` set to the other project's nixpkgs, what both build
is built once.

## The rules

`checks.astra` fails, listing every rule broken, when:

| Rule | Broken when |
|---|---|
| `MISSING_DECISION` | a universe doesn't select an option for a decision |
| `UNKNOWN_OPTION` | it selects an option the decision doesn't have |
| `EXCLUDED_OPTION_SELECTED` | it selects an excluded option |
| `UNKNOWN_DECISION` | it selects an option for something that isn't a decision |
| `UNKNOWN_DERIVED_FROM` | it derives from a universe that doesn't exist |
| `DERIVED_FROM_CYCLE` | it derives, in the end, from itself |
| `EMPTY_COLLECTION` | a decision has no options |
| `INVALID_INSIGHT_REF` | an option cites a prior insight that doesn't exist |
| `INVALID_EVIDENCE_SOURCE` | a piece of evidence hasn't exactly one of `result`, `doi` and `content` |
| `MISSING_DESCRIPTION` | a result has no `meta.description` |
| `INVALID_TYPE` | a result's `meta.astra.type` isn't one of the five |

The first eight also stop `selected` from evaluating. Everything else,
such as a misspelt result or a missing file, is a Nix error.

## Publishing

Give the results a `meta.license`, and put the flake in a public git
repository. To let others fetch results rather than rebuild them, copy them
to a binary cache (`nix copy --to <cache> <paths>`) and name it in the
flake's `nixConfig.extra-substituters`, with its public key.
