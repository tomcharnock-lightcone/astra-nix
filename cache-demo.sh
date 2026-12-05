#!/usr/bin/env bash
# The cache demo, with plain Nix commands. iris and knn copy their results to a
# binary cache: a folder here, laid out as an HTTP or S3 cache is. Then
# someone with an empty Nix store uses it. Everything it makes goes in .demo/;
# to remove it:
#
#   chmod -R u+w .demo && rm -rf .demo
set -euo pipefail
cd "$(dirname "$0")"
system=$(nix eval --raw --impure --expr builtins.currentSystem)
demo=$PWD/.demo
if [ -e "$demo" ]; then
  chmod -R u+w "$demo"
  rm -rf "$demo"
fi
mkdir -p "$demo"
step() { printf '\n== %s\n\n' "$*"; }

# The cache signs what it holds; readers trust its public key.
nix key generate-secret --key-name astra-demo-1 >"$demo/secret.key"
nix key convert-secret-to-public <"$demo/secret.key" >"$demo/public.key"
cache="file://$demo/cache?secret-key=$demo/secret.key&compression=zstd"

# A Nix store with nothing in it, which knows the demo cache (and nixpkgs'
# own, for any toolchain a step needs).
empty() {
  local command=$1
  shift
  nix "$command" --store "local?root=$demo/empty-store" \
    --option substituters "file://$demo/cache https://cache.nixos.org" \
    --option trusted-public-keys "$(cat "$demo/public.key") cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY=" \
    --option narinfo-cache-negative-ttl 0 "$@"
}

# Every result of a project: its checks hold them all.
results() { nix eval --raw "./$1#checks.$system" --apply 'cs: toString (map (c: c.outPath) (builtins.attrValues cs))'; }

step "1. iris builds its results and copies them to the cache"
(cd iris && nix flake check 2>/dev/null)
# shellcheck disable=SC2046
nix copy --to "$cache" $(results iris)
echo "copied $(results iris | wc -w) paths"

step "2. A colleague with an empty store builds knn on iris. What would run?"
(cd knn && empty build --dry-run ".#legacyPackages.$system.mlp_knn.against_baseline" ".#legacyPackages.$system.mlp_svm.against_baseline" 2>&1) | awk '
  /will be built/ { built = 1; fetched = 0; next }
  /will be fetched/ { built = 0; fetched = 1; print "fetched: " $0; next }
  built && /\.drv$/ { sub(/.*\/[a-z0-9]{32}-/, ""); print "  runs:   " $0 }
  fetched && /\.(json|csv|npy|png|md)$/ { sub(/.*\/[a-z0-9]{32}-/, ""); print "  from the cache: " $0 }
'

step "3. knn copies its results too. A reader with that empty store gets them all, and runs nothing (--max-jobs 0)"
(cd knn && nix flake check 2>/dev/null)
# shellcheck disable=SC2046
nix copy --to "$cache" $(results knn)
(cd knn && empty build --max-jobs 0 --no-link ".#checks.$system.mlp_knn-against_baseline" ".#checks.$system.mlp_svm-against_baseline" 2>"$demo/reader.log")
echo "fetched $(grep -c "^copying path" "$demo/reader.log") paths, built nothing."
path=$(cd knn && nix eval --raw ".#legacyPackages.$system.mlp_knn.against_baseline.outPath")
echo
echo "mlp_knn.against_baseline:"
cat "$demo/empty-store$path"
