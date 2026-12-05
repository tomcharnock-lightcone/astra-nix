## analyses

Sub-analyses, by id: modules with these same options, usually
imported from a file\. Their decisions are set by this analysis’s
universes, by address, unless bound with ` from `\.



*Type:*
attribute set of (submodule)



*Default:*

```nix
{ }
```



*Example:*

```nix
{ classification = { imports = [ ./classification ]; data.split.from = "split"; }; }
```



## data



The files the analysis starts from, by id\.



*Type:*
attribute set of (submodule)



*Default:*

```nix
{ }
```



## data\.\<name>\.description



What the file holds\.



*Type:*
null or string



*Default:*

```nix
null
```



## data\.\<name>\.from



Binds a sub-analysis’s data to something of the analysis that
declares the sub-analysis: an address read there\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"feature_extraction.features"
```



## data\.\<name>\.source



The file: a path in the flake, or a function from ` pkgs ` to a
fixed-output derivation that fetches it (its hash fixes the
bytes)\. Leave it out in a sub-analysis, and the analysis that
uses the sub-analysis binds it with ` from `\.



*Type:*
null or absolute path or function that evaluates to a(n) package



*Default:*

```nix
null
```



*Example:*

```nix
pkgs: pkgs.fetchurl { url = "https://…/iris.csv"; hash = "sha256-…"; }
```



## decisions



The scientific choices, by id\.



*Type:*
attribute set of (submodule)



*Default:*

```nix
{ }
```



## decisions\.\<name>\.description



The scientific choice\.



*Type:*
null or string



*Default:*

```nix
null
```



## decisions\.\<name>\.from



Binds a sub-analysis’s decision to a decision of the analysis
that declares the sub-analysis: it then selects what that one
selects, and universes don’t set it\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"random_seed"
```



## decisions\.\<name>\.options



The options, by id\. A universe selects one by its id\.



*Type:*
attribute set of (submodule)



## decisions\.\<name>\.options\.\<name>\.description



What the option means\.



*Type:*
null or string



*Default:*

```nix
null
```



## decisions\.\<name>\.options\.\<name>\.excluded



Why the option is never selected, if it isn’t\.



*Type:*
null or string



*Default:*

```nix
null
```



## decisions\.\<name>\.options\.\<name>\.insights



Ids of ` priorInsights ` that support the option\.



*Type:*
list of string



*Default:*

```nix
[ ]
```



## decisions\.\<name>\.rationale



Why it’s a decision, not a fixed choice\.



*Type:*
null or string



*Default:*

```nix
null
```



## description



What the analysis does\.



*Type:*
null or string



*Default:*

```nix
null
```



## environment



Packages on every recipe’s PATH, from the flake’s pinned
nixpkgs\. A sub-analysis without one uses its parent’s\.



*Type:*
null or (function that evaluates to a(n) list of package)



*Default:*

```nix
null
```



*Example:*

```nix
pkgs: [ (pkgs.python3.withPackages (ps: [ ps.numpy ])) ]
```



## findings



What the analysis concludes, by id\. Read only at the top\.



*Type:*
attribute set of (submodule)



*Default:*

```nix
{ }
```



## findings\.\<name>\.claim



What is claimed\.



*Type:*
string



## findings\.\<name>\.evidence



What supports it: each item has one of ` artifact ` and ` doi `\.



*Type:*
non-empty (list of (submodule))



## findings\.\<name>\.evidence\.\*\.artifact



An output’s address, pinned or not\.



*Type:*
null or string



*Default:*

```nix
null
```



## findings\.\<name>\.evidence\.\*\.doi



A DOI\.



*Type:*
null or string



*Default:*

```nix
null
```



## findings\.\<name>\.evidence\.\*\.location



Where in the DOI’s work\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"page=6"
```



## outputs



What the analysis makes, by id: one result per universe, or one result if nothing it’s made from depends on a universe\.



*Type:*
attribute set of (submodule)



*Default:*

```nix
{ }
```



## outputs\.\<name>\.command



The recipe: a function from ` { inputs, decisions, pkgs } ` to
a shell script that writes the result to ` $out `\. It runs in
Nix’s build sandbox, which holds only what the script names\.
Code comes in as Nix paths (` ${./src/split.py} `), so it is
part of what the result is made from\.



*Type:*
function that evaluates to a(n) string



*Example:*

```nix
{ inputs, decisions, ... }: "python ${./src/split.py} ${inputs.measurements} ${decisions.test_split} > $out"
```



## outputs\.\<name>\.decisions



The decisions the recipe is made with\. The command gets only
these, as the ids of the options selected\.



*Type:*
list of string



*Default:*

```nix
[ ]
```



## outputs\.\<name>\.description



What the result shows\.



*Type:*
null or string



*Default:*

```nix
null
```



## outputs\.\<name>\.environment



Packages on the recipe’s PATH, if not its analysis’s\.



*Type:*
null or (function that evaluates to a(n) list of package)



*Default:*

```nix
null
```



## outputs\.\<name>\.format



The result’s file extension\.



*Type:*
string matching the pattern \[a-z0-9]\[a-z0-9_\.±]\*



*Example:*

```nix
"json"
```



## outputs\.\<name>\.inputs



What the recipe reads, by name: data, other outputs, or
elements of flakes under ` uses `\. The command gets each as the
store path of its file\.



*Type:*
attribute set of string



*Default:*

```nix
{ }
```



*Example:*

```nix
{
  accuracy = "classification.accuracy";
  baseline = "classification.accuracy#baseline";
}
```



## outputs\.\<name>\.type



What kind of result it is\.



*Type:*
one of “metric”, “figure”, “table”, “data”, “report”



## priorInsights



What the analysis builds on, by id\.



*Type:*
attribute set of (submodule)



*Default:*

```nix
{ }
```



## priorInsights\.\<name>\.claim



What is claimed\.



*Type:*
string



## priorInsights\.\<name>\.evidence



What supports it: each item has one of ` artifact ` and ` doi `\.



*Type:*
non-empty (list of (submodule))



## priorInsights\.\<name>\.evidence\.\*\.artifact



An output’s address, pinned or not\.



*Type:*
null or string



*Default:*

```nix
null
```



## priorInsights\.\<name>\.evidence\.\*\.doi



A DOI\.



*Type:*
null or string



*Default:*

```nix
null
```



## priorInsights\.\<name>\.evidence\.\*\.location



Where in the DOI’s work\.



*Type:*
null or string



*Default:*

```nix
null
```



*Example:*

```nix
"page=6"
```



## universes



Each universe selects an option for every decision of the
analysis and its sub-analyses\. Read only at the top: a
sub-analysis’s universes mean nothing\.



*Type:*
attribute set of (submodule)



*Default:*

```nix
{ }
```



## universes\.\<name>\.decisions



The option selected for each decision, by the decision’s address\.



*Type:*
attribute set of string



*Default:*

```nix
{ }
```



*Example:*

```nix
{
  "classification.classifier" = "svm";
  test_split = "twenty_pct";
}
```



## universes\.\<name>\.derivedFrom



A universe whose selections this one starts from\.



*Type:*
null or string



*Default:*

```nix
null
```



## universes\.\<name>\.description



What this specification is\.



*Type:*
null or string



*Default:*

```nix
null
```



## uses



Other analyses’ flakes, by id, read as they are locked: their
data, outputs with one result, and results pinned to their own
universes\. Nothing of theirs is set from here\.



*Type:*
attribute set of raw value



*Default:*

```nix
{ }
```



*Example:*

```nix
{ iris = inputs.iris; }
```


