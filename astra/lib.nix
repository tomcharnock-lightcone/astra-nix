# mkFlake: an analysis in, a flake's outputs out.
#
#   outputs = inputs: inputs.astra.lib.mkFlake { inherit inputs; } { …the analysis… };
#
# gives, for each system,
#
#   astra                                   the analysis described as data (`nix eval --json .#astra`)
#   legacyPackages.<sys>.results.<u>.<a>    the result of output <a> in universe <u>
#   legacyPackages.<sys>.data.<a>           the analysis's data files
#   packages.<sys>.default                  every result, laid out as results/<u>/<id>.<format>
#   legacyPackages.<sys>.content.<u>.<a>    a locked result by its sha256: the same path on every system
#   apps.<sys>.lock                         build every result and write astra.lock.json
#   apps.<sys>.publish                      copy every result, by key and by content, to a cache
#   checks.<sys>.lock                       every result still has the bytes astra.lock.json says
#
# Nix does the rest: the pinned nixpkgs is the environment, `nix build` is
# the runner, the sandbox keeps a recipe to what it names, and the store
# and binary caches hold the results.
{ lib }:
let
  inherit (lib)
    all
    any
    attrByPath
    attrNames
    attrValues
    concatLists
    concatMap
    concatStringsSep
    elem
    elemAt
    filter
    filterAttrs
    findFirst
    foldl'
    genAttrs
    getAttrFromPath
    head
    init
    isFunction
    last
    length
    listToAttrs
    mapAttrs
    mapAttrsToList
    nameValuePair
    recursiveUpdate
    removePrefix
    setAttrByPath
    splitString
    tail
    unique
    ;

  schema = import ./schema.nix;

  isId = s: builtins.match "[a-z][a-z0-9_]*" s != null;
  join = concatStringsSep ".";
  clean = filterAttrs (_: v: v != null && v != [ ] && v != { });

  # "classification.accuracy#baseline" -> { path = [ "classification" "accuracy" ]; pin = "baseline"; }
  parse =
    s:
    let
      parts = splitString "#" s;
      path = splitString "." (head parts);
    in
    {
      text = s;
      inherit path;
      pin = if length parts > 1 then elemAt parts 1 else null;
      ok = length parts <= 2 && all isId path && (length parts == 1 || isId (elemAt parts 1));
    };

  defaultSystems = [
    "x86_64-linux"
    "aarch64-linux"
    "x86_64-darwin"
    "aarch64-darwin"
  ];

  mkFlake =
    {
      inputs,
      systems ? defaultSystems,
    }:
    definition:
    let
      self = inputs.self;
      top =
        (lib.evalModules {
          modules = [
            schema
            definition
          ];
        }).config;

      # The analysis and its sub-analyses, by path from the top.
      nodeAt = path: foldl' (n: id: n.analyses.${id}) top path;
      nodes =
        let
          go =
            path: node:
            [ { inherit path node; } ]
            ++ concatLists (mapAttrsToList (id: n: go (path ++ [ id ]) n) node.analyses);
        in
        go [ ] top;
      at = path: id: join (path ++ [ id ]);
      where = path: if path == [ ] then "the analysis" else "`${join path}`";

      # What an address names, read from the analysis at `path`; null if nothing.
      lookup =
        path: segs:
        let
          go =
            prefix: node: segs:
            let
              id = head segs;
              rest = tail segs;
              found = kind: value: {
                inherit kind id value;
                path = prefix;
              };
            in
            if rest == [ ] then
              if node.data ? ${id} then
                found "data" node.data.${id}
              else if node.outputs ? ${id} then
                found "output" node.outputs.${id}
              else if node.decisions ? ${id} then
                found "decision" node.decisions.${id}
              else
                null
            else if node.analyses ? ${id} then
              go (prefix ++ [ id ]) node.analyses.${id} rest
            else if node.uses ? ${id} then
              {
                kind = "remote";
                flake = node.uses.${id};
                address = join rest;
                via = prefix ++ [ id ];
              }
            else
              null;
        in
        go path (nodeAt path) segs;

      # Universes. An analysis without any has one, `default`.
      universes =
        if top.universes != { } then
          top.universes
        else
          {
            default = {
              description = null;
              derivedFrom = null;
              decisions = { };
            };
          };
      acyclic =
        u:
        let
          go =
            seen: v:
            let
              x = top.universes.${v} or null;
            in
            if elem v seen then
              false
            else if x == null || x.derivedFrom == null then
              true
            else
              go (seen ++ [ v ]) x.derivedFrom;
        in
        go [ ] u;
      selections = mapAttrs (
        u: x: (if x.derivedFrom == null then { } else selections.${x.derivedFrom} or { }) // x.decisions
      ) universes;

      # The option a decision selects in universe u; bound decisions follow their binding.
      select =
        u: path: id:
        let
          d = (nodeAt path).decisions.${id};
          r = lookup (init path) (splitString "." d.from);
        in
        if d.from != null then select u r.path r.id else selections.${u}.${at path id};

      decisionAddresses = concatMap (
        { path, node }: map (at path) (attrNames (filterAttrs (_: d: d.from == null) node.decisions))
      ) nodes;
      outputAddresses = concatMap ({ path, node }: map (at path) (attrNames node.outputs)) nodes;
      outputAt =
        a:
        let
          segs = splitString "." a;
        in
        (nodeAt (init segs)).outputs.${last segs};

      # Results per universe, or one result: as in ASTRA.
      perUniverse = genAttrs outputAddresses (
        a:
        let
          segs = splitString "." a;
          o = outputAt a;
        in
        o.decisions != [ ] || any (s: readsPerUniverse (init segs) (parse s)) (attrValues o.inputs)
      );
      readsPerUniverse =
        path: a:
        let
          r = lookup path a.path;
        in
        if a.pin != null || r == null then
          false
        else if r.kind == "output" then
          perUniverse.${at r.path r.id}
        else if r.kind == "data" && r.value.from != null && r.path != [ ] then
          readsPerUniverse (init r.path) (parse r.value.from)
        else
          false;

      # ---- Checks: each a list of messages, empty if the analysis keeps the rule.

      err = code: message: [ "${code}: ${message}" ];

      checkRemote =
        what: a: r:
        let
          d = r.flake.astra or null;
          via = join r.via;
        in
        if d == null then
          err "NOT_AN_ANALYSIS" "${what} reads `${a.text}`, but `${via}`'s flake has no `astra` output"
        else if d.data ? ${r.address} then
          if d.data.${r.address} ? from then
            err "UNRESOLVED_ADDRESS" "${what} reads `${a.text}`, which is bound in `${via}`, not a file of it"
          else
            [ ]
        else if !(d.outputs ? ${r.address}) then
          err "UNRESOLVED_ADDRESS" "${what} reads `${a.text}`, but `${via}` has no data or output `${r.address}`"
        else if a.pin != null && !(d.universes ? ${a.pin}) then
          err "UNKNOWN_PIN_UNIVERSE" "${what} reads `${a.text}`, but `${via}` has no universe `${a.pin}`"
        else if a.pin == null && d.outputs.${r.address}.perUniverse then
          err "UNPINNED_READ" "${what} reads `${a.text}`, which has a result per universe of `${via}`: pin one, as `${a.text}#<universe>`"
        else
          [ ];

      # An address read from the analysis at `path`: data or an output, here or through `uses`.
      checkRead =
        what: path: s:
        let
          a = parse s;
          r = if a.ok then lookup path a.path else null;
        in
        if !a.ok then
          err "INVALID_ADDRESS" "${what}: `${s}` isn't an address"
        else if r == null then
          err "UNRESOLVED_ADDRESS" "${what} reads `${s}`, which ${where path} doesn't have"
        else if r.kind == "decision" then
          err "UNRESOLVED_ADDRESS" "${what} reads `${s}`, which is a decision"
        else if r.kind == "remote" then
          checkRemote what a r
        else if a.pin != null && !(universes ? ${a.pin}) then
          err "UNKNOWN_PIN_UNIVERSE" "${what} reads `${s}`, but the analysis has no universe `${a.pin}`"
        else
          [ ];

      checkData =
        path: id: x:
        let
          what = "data `${at path id}`";
        in
        if x.source != null && x.from != null then
          err "INVALID_DATA_SOURCE" "${what} has both `source` and `from`"
        else if x.source == null && x.from == null then
          err "UNBOUND_DATA" (
            if path == [ ] then
              "${what} has no `source`"
            else
              "${what} has no `source`, and where `${join path}` is declared nothing binds it with `from`"
          )
        else if x.from != null && path == [ ] then
          err "UNBOUND_DATA" "${what}: only a sub-analysis's data is bound with `from`; give it a `source`"
        else if x.from != null then
          checkRead what (init path) x.from
        else
          [ ];

      checkDecision =
        path: id: d:
        let
          what = "decision `${at path id}`";
          insights = (nodeAt path).priorInsights;
          a = parse d.from;
          r = if d.from != null && a.ok && a.pin == null then lookup (init path) a.path else null;
          missing = filter (o: !(d.options ? ${o})) (attrNames r.value.options);
        in
        concatMap (o: if isId o then [ ] else err "INVALID_ID" "${what}: option `${o}` isn't an id") (
          attrNames d.options
        )
        ++ (if d.options == { } then err "EMPTY_COLLECTION" "${what} has no options" else [ ])
        ++ concatLists (
          mapAttrsToList (
            o: x:
            concatMap (
              i:
              if insights ? ${i} then
                [ ]
              else
                err "INVALID_INSIGHT_REF" "${what}: option `${o}` cites `${i}`, which isn't a prior insight of ${where path}"
            ) x.insights
          ) d.options
        )
        ++ (
          if d.from == null then
            [ ]
          else if path == [ ] then
            err "UNBOUND_DECISION" "${what}: only a sub-analysis's decision is bound with `from`"
          else if r == null || r.kind != "decision" then
            err "UNRESOLVED_ADDRESS" "${what} is bound to `${d.from}`, which isn't a decision of ${where (init path)}"
          else if missing != [ ] then
            err "UNKNOWN_OPTION" "${what} is bound to `${d.from}`, whose option `${head missing}` isn't one of its own"
          else
            [ ]
        );

      checkOutput =
        path: id: o:
        let
          what = "output `${at path id}`";
        in
        concatLists (
          mapAttrsToList (
            n: s:
            (if isId n then [ ] else err "INVALID_ID" "${what}: input name `${n}` isn't an id")
            ++ checkRead "${what}" path s
          ) o.inputs
        )
        ++ concatMap (
          s:
          let
            a = parse s;
            r = if a.ok && a.pin == null then lookup path a.path else null;
          in
          if r != null && r.kind == "decision" then
            [ ]
          else
            err "UNRESOLVED_ADDRESS" "${what} is made with `${s}`, which isn't a decision of ${where path} or its sub-analyses"
        ) o.decisions;

      checkInsights =
        path: kind: insights:
        concatLists (
          mapAttrsToList (
            id: x:
            concatMap (
              e:
              let
                what = "${kind} `${at path id}`";
                a = parse e.artifact;
                r = if a.ok then lookup path a.path else null;
              in
              if length (filter (x: x != null) [ e.artifact e.doi e.content ]) != 1 then
                err "INVALID_EVIDENCE_SOURCE" "${what}: each piece of evidence has one of `artifact`, `doi` and `content`"
              else if e.artifact == null then
                [ ]
              else if r != null && r.kind == "data" then
                err "UNRESOLVED_ADDRESS" "${what} cites `${e.artifact}`, which is data, not an output"
              else
                checkRead what path e.artifact
            ) x.evidence
          ) insights
        );

      checkNode =
        { path, node }:
        let
          ids = concatMap attrNames [
            node.data
            node.outputs
            node.decisions
            node.analyses
            node.uses
          ];
          others = concatMap attrNames [
            node.priorInsights
            (if path == [ ] then node.findings else { })
          ];
        in
        concatMap (i: err "INVALID_ID" "`${i}` in ${where path} isn't an id ([a-z][a-z0-9_]*)") (
          filter (i: !isId i) (ids ++ others)
        )
        ++ concatMap (i: err "AMBIGUOUS_ID" "${where path} has more than one element `${i}`") (
          unique (filter (i: length (filter (j: j == i) ids) > 1) ids)
        )
        ++ concatLists (mapAttrsToList (checkData path) node.data)
        ++ concatLists (mapAttrsToList (checkDecision path) node.decisions)
        ++ concatLists (mapAttrsToList (checkOutput path) node.outputs)
        ++ checkInsights path "prior insight" node.priorInsights;

      checkUniverse =
        u: x:
        let
          what = "universe `${u}`";
          sel = selections.${u};
          decisionAt = a: (lookup [ ] (splitString "." a)).value;
        in
        (if isId u then [ ] else err "INVALID_ID" "${what}: `${u}` isn't an id")
        ++ concatLists (
          mapAttrsToList (
            k: _:
            let
              r = lookup [ ] (splitString "." k);
            in
            if r == null || r.kind != "decision" then
              err "UNRESOLVED_ADDRESS" "${what} sets `${k}`, which isn't a decision of the analysis or its sub-analyses"
            else if r.value.from != null then
              err "BOUND_DECISION" "${what} sets `${k}`, which is bound to `${r.value.from}`"
            else
              [ ]
          ) x.decisions
        )
        ++ (
          if x.derivedFrom != null && !(top.universes ? ${x.derivedFrom}) then
            err "UNKNOWN_DERIVED_FROM" "${what} derives from `${x.derivedFrom}`, which isn't a universe"
          else if !(acyclic u) then
            err "DERIVED_FROM_CYCLE" "${what} derives from itself, through `derivedFrom`"
          else
            concatMap (
              a:
              let
                d = decisionAt a;
                o = sel.${a};
              in
              if !(sel ? ${a}) then
                err "MISSING_DECISION" "${what} doesn't set `${a}`"
              else if !(d.options ? ${o}) then
                err "UNKNOWN_OPTION" "${what} selects `${o}` for `${a}`, which has no such option"
              else if d.options.${o}.excluded != null then
                err "EXCLUDED_OPTION_SELECTED" "${what} selects `${o}` for `${a}`, which is excluded: ${d.options.${o}.excluded}"
              else
                [ ]
            ) decisionAddresses
        );

      errors =
        concatMap checkNode nodes
        ++ (
          if top.universes == { } then
            if decisionAddresses != [ ] then
              err "MISSING_UNIVERSE" "the analysis has decisions but no universes"
            else
              [ ]
          else
            concatLists (mapAttrsToList checkUniverse top.universes)
        )
        ++ checkInsights [ ] "finding" top.findings;

      valid =
        errors == [ ]
        || throw (
          "astra: the analysis breaks ${toString (length errors)} rule${
            if length errors > 1 then "s" else ""
          }:\n" + concatMapStrings (e: "  ${e}\n") errors
        );
      concatMapStrings = f: l: lib.concatStrings (map f l);
      guard = builtins.seq valid;

      lockFile = self + "/astra.lock.json";
      lock = if builtins.pathExists lockFile then builtins.fromJSON (builtins.readFile lockFile) else null;

      # ---- The analysis as data: what any tool reads, without Nix's help.

      byAddress =
        f: field:
        listToAttrs (
          concatMap (
            { path, node }: mapAttrsToList (id: x: nameValuePair (at path id) (f path id x)) node.${field}
          ) nodes
        );
      evidence = e: clean (e // { quote = if e.quote == null then null else clean e.quote; });
      description = {
        standard = "astra-nix 0";
        inherit (top) label description tags;
        analyses = listToAttrs (
          map ({ path, node }: nameValuePair (join path) (clean { inherit (node) label description tags; })) (
            filter (n: n.path != [ ]) nodes
          )
        );
        # Where each comes from is in flake.lock.
        uses = byAddress (_: _: f: clean { description = f.astra.description or null; }) "uses";
        data = byAddress (_: _: x: clean { inherit (x) label description from; }) "data";
        decisions = byAddress (
          _: _: d:
          clean {
            inherit (d) label description rationale from;
            options = mapAttrs (_: o: clean { inherit (o) label description excluded insights; }) d.options;
          }
        ) "decisions";
        outputs = byAddress (
          path: id: o:
          clean {
            inherit (o)
              type
              format
              label
              description
              inputs
              decisions
              hash
              ;
          }
          // {
            perUniverse = perUniverse.${at path id};
          }
        ) "outputs";
        universes = mapAttrs (
          u: x:
          clean {
            inherit (x) description derivedFrom;
            selects = selections.${u};
          }
        ) universes;
        priorInsights = byAddress (_: _: x: clean x // { evidence = map evidence x.evidence; }) "priorInsights";
        findings = mapAttrs (_: x: clean x // { evidence = map evidence x.evidence; }) top.findings;
        inherit lock;
      };

      perSystem =
        system:
        let
          pkgs = inputs.nixpkgs.legacyPackages.${system};
          jq = "${pkgs.jq}/bin/jq";

          environmentAt =
            path: o:
            let
              up =
                p:
                let
                  e = (nodeAt p).environment;
                in
                if e != null then
                  e
                else if p == [ ] then
                  (_: [ ])
                else
                  up (init p);
            in
            if o.environment != null then o.environment else up path;

          file =
            x:
            if isFunction x.source then
              x.source pkgs
            else
              builtins.path {
                path = x.source;
                name = baseNameOf x.source;
              };
          dataTree =
            node:
            mapAttrs (_: file) (filterAttrs (_: x: x.source != null) node.data)
            // mapAttrs (_: dataTree) node.analyses;
          data = dataTree top;

          # What an address read from the analysis at `path` gives in universe u: a store path.
          read =
            u: path: s:
            let
              a = parse s;
              v = if a.pin != null then a.pin else u;
              r = lookup path a.path;
            in
            if r.kind == "remote" then
              readRemote a r
            else if r.kind == "data" then
              if r.value.from != null then
                read v (init r.path) r.value.from
              else
                getAttrFromPath (r.path ++ [ r.id ]) data
            else
              getAttrFromPath (r.path ++ [ r.id ]) results.${v};
          readRemote =
            a: r:
            let
              d = r.flake.astra;
              theirs = r.flake.legacyPackages.${system};
              segs = splitString "." r.address;
              u = if a.pin != null then a.pin else head (attrNames d.universes);
            in
            if d.data ? ${r.address} then
              getAttrFromPath segs theirs.data
            else
              # The bytes they published, where their lock has them; else their recipe.
              attrByPath ([ u ] ++ segs) (getAttrFromPath segs theirs.results.${u}) (theirs.content or { });

          # A result: its output's recipe, with what it reads and the options it's made with.
          result =
            u: path: id: o:
            let
              decisions = foldl' recursiveUpdate { } (
                map (
                  s:
                  let
                    r = lookup path (splitString "." s);
                  in
                  setAttrByPath (splitString "." s) (select u r.path r.id)
                ) o.decisions
              );
              inputs = mapAttrs (_: read u path) o.inputs;
            in
            pkgs.runCommand "${id}.${o.format}" (
              {
                nativeBuildInputs = environmentAt path o pkgs;
              }
              # A fetch: network access, and these bytes or nothing.
              // lib.optionalAttrs (o.hash != null) {
                outputHashMode = "flat";
                outputHashAlgo = "sha256";
                outputHash = removePrefix "sha256:" o.hash;
                # nixpkgs' OpenSSL reads the first; other tools, the second.
                NIX_SSL_CERT_FILE = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
                SSL_CERT_FILE = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
                # Proxies from outside, but not NIX_SSL_CERT_FILE: the daemon's
                # path for it doesn't exist in the sandbox.
                impureEnvVars = filter (v: v != "NIX_SSL_CERT_FILE") lib.fetchers.proxyImpureEnvVars;
              }
            ) ''
              # A scratch home: tools such as matplotlib write their caches there.
              export HOME=$TMPDIR
              ${o.command { inherit inputs decisions pkgs; }}
            '';
          resultTree =
            u: path: node:
            mapAttrs (result u path) node.outputs
            // mapAttrs (id: resultTree u (path ++ [ id ])) node.analyses;
          results = mapAttrs (u: _: resultTree u [ ] top) universes;

          # A locked result by its bytes: a path made from its sha256 and name
          # alone, so the same on every system. Any store or cache that has
          # those bytes can serve it, signed or not, since Nix checks them.
          # Failing that, it's built by key, and must come out with those bytes.
          # Locked on another system only, it gives that system's bytes.
          entry =
            address:
            lock.${system}.${address}
              or (findFirst (e: e != null) null (map (s: lock.${s}.${address} or null) (attrNames lock)));
          byContent =
            address: file:
            let
              e = if lock == null then null else entry address;
            in
            if e == null then
              null
            else
              pkgs.runCommand file.name {
                outputHashMode = "flat";
                outputHashAlgo = "sha256";
                outputHash = removePrefix "sha256:" e.sha256;
              } "cp ${file} $out";
          contentTree =
            u: path: node:
            filterAttrs (_: v: v != null) (
              mapAttrs (
                id: _:
                let
                  a = at path id;
                in
                byContent (if perUniverse.${a} then "${a}#${u}" else a) (getAttrFromPath (path ++ [ id ]) results.${u})
              ) node.outputs
            )
            // mapAttrs (id: contentTree u (path ++ [ id ])) node.analyses;
          content = mapAttrs (u: _: contentTree u [ ] top) universes;

          # Each result once: per universe, or one result.
          every = concatMap (
            a:
            let
              segs = splitString "." a;
              one = u: {
                address = if u == null then a else "${a}#${u}";
                file = getAttrFromPath segs results.${if u == null then head (attrNames universes) else u};
                place = concatStringsSep "/" (
                  init segs
                  ++ [ "results" ]
                  ++ lib.optional (u != null) u
                  ++ [ "${last segs}.${(outputAt a).format}" ]
                );
              };
            in
            if perUniverse.${a} then map one (attrNames universes) else [ (one null) ]
          ) outputAddresses;

          # nixpkgs marks small helpers like these never to be fetched; they
          # are published like results, so a reader can fetch them too.
          fetchable = d: d.overrideAttrs { allowSubstitutes = true; };
          view = fetchable (
            pkgs.linkFarm "results" (
              map (x: {
                name = x.place;
                path = x.file;
              }) every
              ++ [
                {
                  name = "astra.json";
                  path = fetchable (pkgs.writeText "astra.json" (builtins.toJSON description));
                }
              ]
            )
          );

          # Address -> sha256 and size, built in the sandbox from the results.
          hashes =
            pkgs.runCommand "astra-lock-${system}.json"
              {
                files = builtins.toJSON (listToAttrs (map (x: nameValuePair x.address "${x.file}") every));
                passAsFile = [ "files" ];
              }
              ''
                ${jq} -r 'to_entries[] | "\(.key)\t\(.value)"' "$filesPath" |
                  while IFS=$'\t' read -r address file; do
                    ${jq} -n --arg a "$address" --arg h "sha256:$(sha256sum "$file" | cut -d' ' -f1)" \
                      --argjson s "$(stat -c %s "$file")" '{($a): {sha256: $h, size: $s}}'
                  done | ${jq} -S -s 'add // {}' > $out
              '';

          lockApp = pkgs.writeShellScript "astra-lock" ''
            set -euo pipefail
            if [ ! -f flake.nix ]; then
              echo "astra: run this beside the analysis's flake.nix" >&2
              exit 1
            fi
            [ -f astra.lock.json ] || echo '{}' > astra.lock.json
            ${jq} -S --arg system ${system} --slurpfile now ${hashes} '.[$system] = $now[0]' \
              astra.lock.json > astra.lock.json.new
            mv astra.lock.json.new astra.lock.json
            echo "astra: astra.lock.json holds the $(${jq} length ${hashes}) results for ${system}"
          '';

          contentPaths = filter (x: x != null) (map (x: byContent x.address x.file) every);
          dataPaths = lib.collect (x: builtins.isString x || lib.isDerivation x) data;
          publishApp = pkgs.writeShellScript "astra-publish" ''
            set -euo pipefail
            if [ $# -ne 1 ]; then
              echo "usage: nix run .#publish -- STORE, such as s3://bucket or file:///srv/cache?secret-key=/path/to/key" >&2
              exit 2
            fi
            nix copy --to "$1" ${view} ${concatStringsSep " " (map toString (contentPaths ++ dataPaths))}
            echo "astra: copied ${toString (length every)} results (${toString (length contentPaths)} of them also by content) and ${toString (length dataPaths)} data files to $1"
          '';

          # Which findings cite each result.
          citations = foldl' (
            acc: { name, value }: acc // { ${name} = (acc.${name} or [ ]) ++ [ value ]; }
          ) { } (
            concatLists (
              mapAttrsToList (
                f: x:
                concatMap (
                  e:
                  let
                    a = parse e.artifact;
                    r = lookup [ ] a.path;
                    addr = join a.path;
                  in
                  if e.artifact == null || r.kind != "output" then
                    [ ]
                  else if a.pin != null then
                    [ (nameValuePair "${addr}#${a.pin}" f) ]
                  else if perUniverse.${addr} then
                    map (u: nameValuePair "${addr}#${u}" f) (attrNames universes)
                  else
                    [ (nameValuePair addr f) ]
                ) x.evidence
              ) top.findings
            )
          );

          lockCheck =
            pkgs.runCommand "astra-lock-check"
              {
                was = builtins.toJSON (if lock == null then null else lock.${system} or null);
                cites = builtins.toJSON citations;
                passAsFile = [
                  "was"
                  "cites"
                ];
              }
              ''
                ${jq} -r -n --slurpfile now ${hashes} --slurpfile was "$wasPath" --slurpfile cites "$citesPath" '
                  $now[0] as $n | $was[0] as $w | $cites[0] as $c |
                  if $w == null then "astra.lock.json has no results for ${system}" else
                  ( [ $n | keys[] | select($w[.] == null) | "new: \(.) is not in astra.lock.json" ]
                  + [ $w | keys[] | select($n[.] == null) | "gone: \(.) is in astra.lock.json, but is not a result" ]
                  + [ $n | keys[] | select($w[.] != null and $w[.].sha256 != $n[.].sha256)
                      | "changed: \(.) has other bytes" + (if $c[.] then ", and findings \($c[.] | join(", ")) cite it" else "" end) ]
                  )[] end' > problems
                if [ -s problems ]; then
                  cat problems >&2
                  echo "astra: once that is what you meant, run: nix run .#lock" >&2
                  exit 1
                fi
                touch $out
              '';
        in
        {
          inherit
            results
            content
            data
            view
            lockApp
            publishApp
            lockCheck
            ;
        };

      bySystem = genAttrs systems perSystem;
    in
    {
      astra = guard description;
      legacyPackages = mapAttrs (_: s: guard { inherit (s) results content data; }) bySystem;
      packages = mapAttrs (_: s: guard { default = s.view; }) bySystem;
      apps = mapAttrs (
        _: s:
        guard {
          lock = {
            type = "app";
            program = "${s.lockApp}";
            meta.description = "Build every result and write its sha256 to astra.lock.json";
          };
          publish = {
            type = "app";
            program = "${s.publishApp}";
            meta.description = "Copy every result, by key and by content, and the data, to a store or cache";
          };
        }
      ) bySystem;
      checks = mapAttrs (_: s: guard { lock = s.lockCheck; }) bySystem;
    };
in
{
  inherit mkFlake schema;
}
