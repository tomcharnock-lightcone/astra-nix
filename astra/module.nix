# The standard's one module: what Nix has no words for. Decisions and their
# options, universes, insights and findings, and the checks that tie them
# together. Everything that builds is plain Nix: a result is a derivation with
# `meta`, made by the project's own Nix files from a universe's selections.
#
# A project evaluates it with `lib.evalModules`, with `pkgs` in `specialArgs`,
# sets `results`, and gives its flake `config.results` and `config.checks`.
{
  lib,
  config,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;
  inherit (builtins)
    attrNames
    concatMap
    concatStringsSep
    elem
    filter
    hasAttr
    isAttrs
    isString
    length
    ;

  text =
    description:
    mkOption {
      type = types.nullOr types.str;
      default = null;
      inherit description;
    };

  option = types.submodule {
    options = {
      label = text "A short name.";
      description = text "What selecting it means.";
      excluded = text "Why it is ruled out, if it is. No universe may select it.";
      insights = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = "Prior insights, by name, that bear on it.";
      };
    };
  };

  decision = types.submodule {
    options = {
      label = text "A short name.";
      description = text "What is being decided.";
      rationale = text "Why these options, and how one is chosen.";
      options = mkOption {
        type = types.attrsOf option;
        description = "The options, by name. A universe selects one by its name, and the project's Nix files are given that name.";
      };
    };
  };

  # The decisions of an analysis and of its sub-analyses, nested as they are.
  analysisModule = {
    options = {
      decisions = mkOption {
        type = types.attrsOf decision;
        default = { };
        description = "The analysis's decisions, by name.";
      };
      analyses = mkOption {
        type = types.attrsOf analysis;
        default = { };
        visible = "shallow";
        description = ''
          Sub-analyses' decisions, by the sub-analysis's name: modules with
          `decisions` and `analyses`, usually imported from the
          sub-analysis's directory. A universe selects them nested under the
          same name.
        '';
      };
    };
  };
  analysis = types.submoduleWith { modules = [ analysisModule ]; };

  universe = types.submodule {
    options = {
      description = text "What sets this universe apart.";
      derivedFrom = text "A universe whose selections this one starts from, changing some.";
      decisions = mkOption {
        type = types.attrsOf types.anything;
        default = { };
        example = lib.literalExpression ''{ test_split = "twenty_pct"; classification.classifier = "svm"; }'';
        description = "Its selections: an option's name for each decision, nested as the sub-analyses are.";
      };
    };
  };

  evidence = types.submodule {
    options = {
      result = mkOption {
        type = types.nullOr types.package;
        default = null;
        example = lib.literalExpression "config.results.baseline.comparison";
        description = "A result, as a Nix value: this project's, or another's through its flake.";
      };
      doi = text "A publication.";
      content = mkOption {
        type = types.nullOr (types.strMatching "sha256:[0-9a-f]{64}");
        default = null;
        description = "A file by its sha256, for one that is neither a result nor published.";
      };
      location = text "Where in it: a page, a table, a key.";
      quote = mkOption {
        type = types.nullOr (
          types.submodule {
            options = {
              exact = mkOption {
                type = types.str;
                description = "The words quoted.";
              };
              prefix = text "What comes just before.";
              suffix = text "What comes just after.";
            };
          }
        );
        default = null;
        description = "The words that support the claim.";
      };
      description = text "What it shows.";
    };
  };

  insight = types.submodule {
    options = {
      label = text "A short name.";
      claim = mkOption {
        type = types.str;
        description = "The claim, in a sentence or two.";
      };
      evidence = mkOption {
        type = types.nonEmptyListOf evidence;
        description = "What supports it. Each piece has one of `result`, `doi` and `content`.";
      };
    };
  };

  # ---- Checks: each a list of messages, empty when the project keeps the rule.

  err = code: message: [ "${code}: ${message}" ];
  join = concatStringsSep ".";

  # Every declared decision, with its path from the top.
  declared =
    node: prefix:
    lib.mapAttrsToList (n: d: {
      path = prefix ++ [ n ];
      decision = d;
    }) node.decisions
    ++ concatMap (n: declared node.analyses.${n} (prefix ++ [ n ])) (attrNames node.analyses);
  decisions = declared config [ ];
  paths = map (d: d.path) decisions;

  # A universe's own selections, and those it starts from: root first.
  chain =
    u: seen:
    let
      from = config.universes.${u}.derivedFrom;
    in
    if from == null || !(hasAttr from config.universes) || elem from seen then
      [ u ]
    else
      chain from (seen ++ [ u ]) ++ [ u ];
  resolve = u: lib.foldl' lib.recursiveUpdate { } (map (v: config.universes.${v}.decisions) (chain u [ ]));

  leaves =
    x: prefix:
    if isAttrs x then
      concatMap (n: leaves x.${n} (prefix ++ [ n ])) (attrNames x)
    else
      [
        {
          path = prefix;
          value = x;
        }
      ];

  cycles =
    u:
    let
      walk =
        v: seen:
        let
          from = config.universes.${v}.derivedFrom;
        in
        if from == null || !(hasAttr from config.universes) then
          false
        else if elem from seen then
          true
        else
          walk from (seen ++ [ from ]);
    in
    walk u [ u ];

  universeErrors =
    concatMap (
      { path, decision }:
      (if decision.options == { } then err "EMPTY_COLLECTION" "decision `${join path}` has no options" else [ ])
      ++ concatMap (
        o:
        filter (x: x != null) (
          map (
            i:
            if hasAttr i config.priorInsights then
              null
            else
              "INVALID_INSIGHT_REF: option `${o}` of `${join path}` cites `${i}`, which isn't a prior insight"
          ) decision.options.${o}.insights
        )
      ) (attrNames decision.options)
    ) decisions
    ++ concatMap (
      u:
      let
        x = config.universes.${u};
        selected = resolve u;
      in
      (
        if x.derivedFrom != null && !(hasAttr x.derivedFrom config.universes) then
          err "UNKNOWN_DERIVED_FROM" "universe `${u}` derives from `${x.derivedFrom}`, which isn't a universe"
        else if cycles u then
          err "DERIVED_FROM_CYCLE" "universe `${u}` derives from itself"
        else
          [ ]
      )
      ++ concatMap (
        { path, decision }:
        let
          o = lib.attrByPath path null selected;
        in
        if o == null then
          err "MISSING_DECISION" "universe `${u}` doesn't select an option for `${join path}`"
        else if !(isString o) || !(hasAttr o decision.options) then
          err "UNKNOWN_OPTION" "universe `${u}` selects `${toString o}` for `${join path}`, which has no such option"
        else if decision.options.${o}.excluded != null then
          err "EXCLUDED_OPTION_SELECTED" "universe `${u}` selects `${o}` for `${join path}`, which is excluded: ${decision.options.${o}.excluded}"
        else
          [ ]
      ) decisions
      ++ concatMap (
        l:
        if elem l.path paths then
          [ ]
        else
          err "UNKNOWN_DECISION" "universe `${u}` selects `${toString l.value}` for `${join l.path}`, which isn't a decision"
      ) (leaves x.decisions [ ])
    ) (attrNames config.universes);

  evidenceErrors = concatMap (
    kind:
    concatMap (
      n:
      concatMap (
        e:
        if length (filter (v: v != null) [ e.result e.doi e.content ]) == 1 then
          [ ]
        else
          err "INVALID_EVIDENCE_SOURCE" "${
            if kind == "findings" then "finding" else "prior insight"
          } `${n}`: each piece of evidence has one of `result`, `doi` and `content`"
      ) config.${kind}.${n}.evidence
    ) (attrNames config.${kind})
  ) [ "priorInsights" "findings" ];

  # Every result, with its path: universe first.
  every =
    x: prefix:
    if lib.isDerivation x then
      [
        {
          path = prefix;
          result = x;
        }
      ]
    else if isAttrs x then
      concatMap (n: every x.${n} (prefix ++ [ n ])) (attrNames x)
    else
      [ ];
  results = every config.results [ ];
  types' = [ "metric" "figure" "table" "data" "report" ];
  metaErrors = concatMap (
    { path, result }:
    (if result.meta.description or null == null then err "MISSING_DESCRIPTION" "result `${join path}` has no `meta.description`" else [ ])
    ++ (
      if elem (result.meta.astra.type or null) types' then
        [ ]
      else
        err "INVALID_TYPE" "result `${join path}`'s `meta.astra.type` isn't one of ${concatStringsSep ", " types'}"
    )
  ) results;

  guard =
    errors: value:
    if errors == [ ] then
      value
    else
      throw "astra: the project breaks ${toString (length errors)} rule${if length errors == 1 then "" else "s"}:\n  ${concatStringsSep "\n  " errors}";
in
{
  imports = [ analysisModule ];

  options = {
    description = text "What the project asks, and what it finds. Its one-line label is the flake's `description`.";

    universes = mkOption {
      type = types.attrsOf universe;
      default.default = { };
      description = "The universes, by name: one selection for every decision. A project without decisions has one, `default`.";
    };

    priorInsights = mkOption {
      type = types.attrsOf insight;
      default = { };
      description = "What was known before, by name: the grounds for the decisions' options.";
    };

    findings = mkOption {
      type = types.attrsOf insight;
      default = { };
      description = "What the project finds, by name, each with its evidence.";
    };

    results = mkOption {
      type = types.lazyAttrsOf types.raw;
      description = ''
        Set by the project: for each universe, its results, made by the
        project's Nix files from `selected.<universe>`. A result is any
        derivation, with `meta.description` (and `meta.longDescription`) and
        `meta.astra.type` (metric, figure, table, data or report). A
        sub-analysis's results sit in an attribute set under its name.
      '';
    };

    selected = mkOption {
      type = types.lazyAttrsOf types.raw;
      readOnly = true;
      description = "Each universe's selections, with those of the universe it derives from: what the project's Nix files are given. Evaluating it checks the decisions and universes.";
    };

    checks = mkOption {
      type = types.lazyAttrsOf types.package;
      readOnly = true;
      description = "For the flake's `checks`: `astra`, which keeps every rule, and every result, so that `nix flake check` builds them all.";
    };
  };

  config = {
    selected = guard universeErrors (lib.mapAttrs (u: _: resolve u) config.universes);
    checks =
      {
        astra = guard (universeErrors ++ evidenceErrors ++ metaErrors) (pkgs.runCommand "astra-rules" { } "touch $out");
      }
      // lib.listToAttrs (
        map (r: lib.nameValuePair (concatStringsSep "-" r.path) r.result) results
      );
  };
}
