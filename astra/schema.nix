# The schema: what an analysis is, as Nix module options.
#
# An analysis is the attribute set a flake passes to `astra.lib.mkFlake`. A
# sub-analysis has the same shape and sits under `analyses`, usually in a
# file of its own. These options are the whole standard; `nix build
# .#docs` in this flake renders them as a field reference.
#
# Addresses are strings, as in ASTRA: an id (`split`), a sub-analysis's
# element (`classification.accuracy`), an element of a flake under `uses`
# (`iris.summary`), and any of these pinned to a universe
# (`classification.accuracy#baseline`). An address is read from the
# analysis it's written in.
let
  analysis =
    { lib, ... }:
    let
      inherit (lib) mkOption types;
      str = types.str;
      address = types.str;

      dataFile = types.submodule {
        options = {
          description = mkOption {
            type = types.nullOr str;
            default = null;
            description = "What the file holds.";
          };
          label = mkOption {
            type = types.nullOr str;
            default = null;
            description = "A short name, for people.";
          };
          source = mkOption {
            type = types.nullOr (types.either types.path (types.functionTo types.package));
            default = null;
            example = lib.literalExpression ''pkgs: pkgs.fetchurl { url = "https://…/iris.csv"; hash = "sha256-…"; }'';
            description = ''
              The file: a path in the flake, or a function from `pkgs` to a
              fixed-output derivation that fetches it (its hash fixes the
              bytes). Leave it out in a sub-analysis, and the analysis that
              uses the sub-analysis binds it with `from`.
            '';
          };
          from = mkOption {
            type = types.nullOr address;
            default = null;
            example = "feature_extraction.features";
            description = ''
              Binds a sub-analysis's data to something of the analysis that
              declares the sub-analysis: an address read there.
            '';
          };
        };
      };

      option = types.submodule {
        options = {
          description = mkOption {
            type = types.nullOr str;
            default = null;
            description = "What the option means.";
          };
          label = mkOption {
            type = types.nullOr str;
            default = null;
            description = "A short name, for people.";
          };
          excluded = mkOption {
            type = types.nullOr str;
            default = null;
            description = "Why the option is never selected, if it isn't.";
          };
          insights = mkOption {
            type = types.listOf types.str;
            default = [ ];
            description = "Ids of `priorInsights` that support the option.";
          };
        };
      };

      decision = types.submodule {
        options = {
          description = mkOption {
            type = types.nullOr str;
            default = null;
            description = "The scientific choice.";
          };
          label = mkOption {
            type = types.nullOr str;
            default = null;
            description = "A short name, for people.";
          };
          rationale = mkOption {
            type = types.nullOr str;
            default = null;
            description = "Why it's a decision, not a fixed choice.";
          };
          options = mkOption {
            type = types.attrsOf option;
            description = "The options, by id. A universe selects one by its id.";
          };
          from = mkOption {
            type = types.nullOr address;
            default = null;
            example = "random_seed";
            description = ''
              Binds a sub-analysis's decision to a decision of the analysis
              that declares the sub-analysis: it then selects what that one
              selects, and universes don't set it.
            '';
          };
        };
      };

      output = types.submodule {
        options = {
          type = mkOption {
            type = types.enum [
              "metric"
              "figure"
              "table"
              "data"
              "report"
            ];
            description = "What kind of result it is.";
          };
          format = mkOption {
            type = types.strMatching "[a-z0-9][a-z0-9_.+-]*";
            example = "json";
            description = "The result's file extension.";
          };
          description = mkOption {
            type = types.nullOr str;
            default = null;
            description = "What the result shows.";
          };
          label = mkOption {
            type = types.nullOr str;
            default = null;
            description = "A short name, for people.";
          };
          inputs = mkOption {
            type = types.attrsOf address;
            default = { };
            example = {
              accuracy = "classification.accuracy";
              baseline = "classification.accuracy#baseline";
            };
            description = ''
              What the recipe reads, by name: data, other outputs, or
              elements of flakes under `uses`. The command gets each as the
              store path of its file.
            '';
          };
          decisions = mkOption {
            type = types.listOf address;
            default = [ ];
            description = ''
              The decisions the recipe is made with. The command gets only
              these, as the ids of the options selected.
            '';
          };
          environment = mkOption {
            type = types.nullOr (types.functionTo (types.listOf types.package));
            default = null;
            description = "Packages on the recipe's PATH, if not its analysis's.";
          };
          hash = mkOption {
            type = types.nullOr (types.strMatching "sha256:[0-9a-f]{64}");
            default = null;
            example = "sha256:063707fa8598dd8de55dce8eca7d460525c5ef26e601c88dca234a3afdf902ec";
            description = ''
              The result's sha256, for a recipe that fetches data. The recipe
              then runs with network access, as a fixed-output derivation, and
              must give exactly these bytes. Its result is found by this hash
              alone: editing the recipe doesn't fetch again.
            '';
          };
          command = mkOption {
            type = types.functionTo str;
            example = lib.literalExpression ''{ inputs, decisions, ... }: "python ''${./src/split.py} ''${inputs.measurements} ''${decisions.test_split} > $out"'';
            description = ''
              The recipe: a function from `{ inputs, decisions, pkgs }` to
              a shell script that writes the result to `$out`. It runs in
              Nix's build sandbox, which holds only what the script names.
              Code comes in as Nix paths (`''${./src/split.py}`), so it is
              part of what the result is made from.
            '';
          };
        };
      };

      evidence = types.submodule {
        options = {
          artifact = mkOption {
            type = types.nullOr address;
            default = null;
            description = "An output's address, pinned or not.";
          };
          doi = mkOption {
            type = types.nullOr str;
            default = null;
            description = "A DOI.";
          };
          location = mkOption {
            type = types.nullOr str;
            default = null;
            example = "page=6";
            description = "Where in the DOI's work.";
          };
          quote = mkOption {
            type = types.nullOr (
              types.submodule {
                options = {
                  exact = mkOption {
                    type = str;
                    description = "The words, exactly as the work has them.";
                  };
                  prefix = mkOption {
                    type = types.nullOr str;
                    default = null;
                    description = "What comes just before, if the words appear more than once.";
                  };
                  suffix = mkOption {
                    type = types.nullOr str;
                    default = null;
                    description = "What comes just after.";
                  };
                };
              }
            );
            default = null;
            description = "A quote from the DOI's work.";
          };
          content = mkOption {
            type = types.nullOr (types.strMatching "sha256:[0-9a-f]{64}");
            default = null;
            description = ''
              A result known by its bytes alone, such as one an earlier
              version of the analysis made: any store or cache that has them
              can serve them, with nothing else to trust.
            '';
          };
          description = mkOption {
            type = types.nullOr str;
            default = null;
            description = "What the evidence is, where `content` alone doesn't say.";
          };
        };
      };

      insight = types.submodule {
        options = {
          label = mkOption {
            type = types.nullOr str;
            default = null;
            description = "A short name, for people.";
          };
          claim = mkOption {
            type = str;
            description = "What is claimed.";
          };
          evidence = mkOption {
            type = types.nonEmptyListOf evidence;
            description = "What supports it: each item has one of `artifact`, `doi` and `content`.";
          };
        };
      };

      universe = types.submodule {
        options = {
          description = mkOption {
            type = types.nullOr str;
            default = null;
            description = "What this specification is.";
          };
          derivedFrom = mkOption {
            type = types.nullOr str;
            default = null;
            description = "A universe whose selections this one starts from.";
          };
          decisions = mkOption {
            type = types.attrsOf str;
            default = { };
            example = {
              test_split = "twenty_pct";
              "classification.classifier" = "svm";
            };
            description = "The option selected for each decision, by the decision's address.";
          };
        };
      };
    in
    {
      options = {
        label = mkOption {
          type = types.nullOr str;
          default = null;
          description = "The analysis's title.";
        };
        description = mkOption {
          type = types.nullOr str;
          default = null;
          description = "What the analysis does.";
        };
        tags = mkOption {
          type = types.listOf str;
          default = [ ];
          description = "Keywords.";
        };
        environment = mkOption {
          type = types.nullOr (types.functionTo (types.listOf types.package));
          default = null;
          example = lib.literalExpression "pkgs: [ (pkgs.python3.withPackages (ps: [ ps.numpy ])) ]";
          description = ''
            Packages on every recipe's PATH, from the flake's pinned
            nixpkgs. A sub-analysis without one uses its parent's.
          '';
        };
        data = mkOption {
          type = types.attrsOf dataFile;
          default = { };
          description = "The files the analysis starts from, by id.";
        };
        decisions = mkOption {
          type = types.attrsOf decision;
          default = { };
          description = "The scientific choices, by id.";
        };
        outputs = mkOption {
          type = types.attrsOf output;
          default = { };
          description = "What the analysis makes, by id: one result per universe, or one result if nothing it's made from depends on a universe.";
        };
        analyses = mkOption {
          type = types.attrsOf (
            types.submoduleWith {
              modules = [ analysis ];
              shorthandOnlyDefinesConfig = false;
            }
          );
          default = { };
          visible = "shallow";
          example = lib.literalExpression ''{ classification = { imports = [ ./classification ]; data.split.from = "split"; }; }'';
          description = ''
            Sub-analyses, by id: modules with these same options, usually
            imported from a file. Their decisions are set by this analysis's
            universes, by address, unless bound with `from`.
          '';
        };
        uses = mkOption {
          type = types.attrsOf types.raw;
          default = { };
          example = lib.literalExpression "{ iris = inputs.iris; }";
          description = ''
            Other analyses' flakes, by id, read as they are locked: their
            data, outputs with one result, and results pinned to their own
            universes. Nothing of theirs is set from here.
          '';
        };
        universes = mkOption {
          type = types.attrsOf universe;
          default = { };
          description = ''
            Each universe selects an option for every decision of the
            analysis and its sub-analyses. Read only at the top: a
            sub-analysis's universes mean nothing.
          '';
        };
        priorInsights = mkOption {
          type = types.attrsOf insight;
          default = { };
          description = "What the analysis builds on, by id.";
        };
        findings = mkOption {
          type = types.attrsOf insight;
          default = { };
          description = "What the analysis concludes, by id. Read only at the top.";
        };
      };
    };
in
analysis
