## analyses

Sub-analyses’ decisions, by the sub-analysis’s name: modules with
` decisions ` and ` analyses `, usually imported from the
sub-analysis’s directory\. A universe selects them nested under the
same name\.



*Type:*
attribute set of (submodule)



*Default:*

```nix
{ }
```



## checks



For the flake’s ` checks `: ` astra `, which keeps every rule, and every result, so that ` nix flake check ` builds them all\.



*Type:*
lazy attribute set of package *(read only)*



*Default:*

```nix
{ }
```



## decisions



The analysis’s decisions, by name\.



*Type:*
attribute set of (submodule)



*Default:*

```nix
{ }
```



## decisions\.\<name>\.description



What is being decided\.



*Type:*
null or string



*Default:*

```nix
null
```



## decisions\.\<name>\.label



A short name\.



*Type:*
null or string



*Default:*

```nix
null
```



## decisions\.\<name>\.options



The options, by name\. A universe selects one by its name, and the project’s Nix files are given that name\.



*Type:*
attribute set of (submodule)



## decisions\.\<name>\.options\.\<name>\.description



What selecting it means\.



*Type:*
null or string



*Default:*

```nix
null
```



## decisions\.\<name>\.options\.\<name>\.excluded



Why it is ruled out, if it is\. No universe may select it\.



*Type:*
null or string



*Default:*

```nix
null
```



## decisions\.\<name>\.options\.\<name>\.insights



Prior insights, by name, that bear on it\.



*Type:*
list of string



*Default:*

```nix
[ ]
```



## decisions\.\<name>\.options\.\<name>\.label



A short name\.



*Type:*
null or string



*Default:*

```nix
null
```



## decisions\.\<name>\.rationale



Why these options, and how one is chosen\.



*Type:*
null or string



*Default:*

```nix
null
```



## description



What the project asks, and what it finds\. Its one-line label is the flake’s ` description `\.



*Type:*
null or string



*Default:*

```nix
null
```



## findings



What the project finds, by name, each with its evidence\.



*Type:*
attribute set of (submodule)



*Default:*

```nix
{ }
```



## findings\.\<name>\.claim



The claim, in a sentence or two\.



*Type:*
string



## findings\.\<name>\.evidence



What supports it\. Each piece has one of ` result `, ` doi ` and ` content `\.



*Type:*
non-empty (list of (submodule))



## findings\.\<name>\.evidence\.\*\.content



A file by its sha256, for one that is neither a result nor published\.



*Type:*
null or string matching the pattern sha256:\[0-9a-f]{64}



*Default:*

```nix
null
```



## findings\.\<name>\.evidence\.\*\.description



What it shows\.



*Type:*
null or string



*Default:*

```nix
null
```



## findings\.\<name>\.evidence\.\*\.doi



A publication\.



*Type:*
null or string



*Default:*

```nix
null
```



## findings\.\<name>\.evidence\.\*\.location



Where in it: a page, a table, a key\.



*Type:*
null or string



*Default:*

```nix
null
```



## findings\.\<name>\.evidence\.\*\.quote



The words that support the claim\.



*Type:*
null or (submodule)



*Default:*

```nix
null
```



## findings\.\<name>\.evidence\.\*\.quote\.exact



The words quoted\.



*Type:*
string



## findings\.\<name>\.evidence\.\*\.quote\.prefix



What comes just before\.



*Type:*
null or string



*Default:*

```nix
null
```



## findings\.\<name>\.evidence\.\*\.quote\.suffix



What comes just after\.



*Type:*
null or string



*Default:*

```nix
null
```



## findings\.\<name>\.evidence\.\*\.result



A result, as a Nix value: this project’s, or another’s through its flake\.



*Type:*
null or package



*Default:*

```nix
null
```



*Example:*

```nix
config.results.baseline.comparison
```



## findings\.\<name>\.label



A short name\.



*Type:*
null or string



*Default:*

```nix
null
```



## priorInsights



What was known before, by name: the grounds for the decisions’ options\.



*Type:*
attribute set of (submodule)



*Default:*

```nix
{ }
```



## priorInsights\.\<name>\.claim



The claim, in a sentence or two\.



*Type:*
string



## priorInsights\.\<name>\.evidence



What supports it\. Each piece has one of ` result `, ` doi ` and ` content `\.



*Type:*
non-empty (list of (submodule))



## priorInsights\.\<name>\.evidence\.\*\.content



A file by its sha256, for one that is neither a result nor published\.



*Type:*
null or string matching the pattern sha256:\[0-9a-f]{64}



*Default:*

```nix
null
```



## priorInsights\.\<name>\.evidence\.\*\.description



What it shows\.



*Type:*
null or string



*Default:*

```nix
null
```



## priorInsights\.\<name>\.evidence\.\*\.doi



A publication\.



*Type:*
null or string



*Default:*

```nix
null
```



## priorInsights\.\<name>\.evidence\.\*\.location



Where in it: a page, a table, a key\.



*Type:*
null or string



*Default:*

```nix
null
```



## priorInsights\.\<name>\.evidence\.\*\.quote



The words that support the claim\.



*Type:*
null or (submodule)



*Default:*

```nix
null
```



## priorInsights\.\<name>\.evidence\.\*\.quote\.exact



The words quoted\.



*Type:*
string



## priorInsights\.\<name>\.evidence\.\*\.quote\.prefix



What comes just before\.



*Type:*
null or string



*Default:*

```nix
null
```



## priorInsights\.\<name>\.evidence\.\*\.quote\.suffix



What comes just after\.



*Type:*
null or string



*Default:*

```nix
null
```



## priorInsights\.\<name>\.evidence\.\*\.result



A result, as a Nix value: this project’s, or another’s through its flake\.



*Type:*
null or package



*Default:*

```nix
null
```



*Example:*

```nix
config.results.baseline.comparison
```



## priorInsights\.\<name>\.label



A short name\.



*Type:*
null or string



*Default:*

```nix
null
```



## results



Set by the project: for each universe, its results, made by the
project’s Nix files from ` selected.<universe> `\. A result is any
derivation, with ` meta.description ` (and ` meta.longDescription `) and
` meta.astra.type ` (metric, figure, table, data or report)\. A
sub-analysis’s results sit in an attribute set under its name\.



*Type:*
lazy attribute set of raw value



*Default:*

```nix
{ }
```



## selected



Each universe’s selections, with those of the universe it derives from: what the project’s Nix files are given\. Evaluating it checks the decisions and universes\.



*Type:*
lazy attribute set of raw value *(read only)*



*Default:*

```nix
{ }
```



## universes



The universes, by name: one selection for every decision\. A project without decisions has one, ` default `\.



*Type:*
attribute set of (submodule)



*Default:*

```nix
{
  default = { };
}
```



## universes\.\<name>\.decisions



Its selections: an option’s name for each decision, nested as the sub-analyses are\.



*Type:*
attribute set of anything



*Default:*

```nix
{ }
```



*Example:*

```nix
{ test_split = "twenty_pct"; classification.classifier = "svm"; }
```



## universes\.\<name>\.derivedFrom



A universe whose selections this one starts from, changing some\.



*Type:*
null or string



*Default:*

```nix
null
```



## universes\.\<name>\.description



What sets this universe apart\.



*Type:*
null or string



*Default:*

```nix
null
```


