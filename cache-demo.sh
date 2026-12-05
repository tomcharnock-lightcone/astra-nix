#!/usr/bin/env bash
# The cache demo. iris and knn publish their results to a binary cache: a
# folder here, laid out as an HTTP or S3 cache is. Then people with an empty
# Nix store use them. Everything it makes goes in .demo/; to remove it:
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

step "1. iris publishes every result, by key and by content"
(cd iris && nix run .#publish -- "$cache" 2>"$demo/publish-iris.log")

step "2. A colleague with an empty store builds knn on iris. What would run?"
(cd knn && empty build --dry-run . 2>&1) | awk '
  /will be built/ { built = 1; fetched = 0; next }
  /will be fetched/ { built = 0; fetched = 1; print "fetched: " $0; next }
  built && /\.drv$/ { sub(/.*\/[a-z0-9]{32}-/, ""); print "  runs:   " $0 }
  fetched && /\.(json|csv|npy|png|md)$/ { sub(/.*\/[a-z0-9]{32}-/, ""); print "  from the cache: " $0 }
'

step "3. knn publishes too. A reader with that empty store gets every knn result, and runs nothing (--max-jobs 0)"
(cd knn && nix run .#publish -- "$cache" 2>"$demo/publish-knn.log")
view=$(cd knn && empty build --max-jobs 0 --no-link --print-out-paths . 2>"$demo/reader.log")
echo "fetched $(grep -c "^copying path" "$demo/reader.log") paths, built nothing:"
(cd "$demo/empty-store$view" && find . -type l | sort)
echo
echo "results/mlp_knn/against_baseline.json:"
cat "$demo/empty-store$(readlink "$demo/empty-store$view/results/mlp_knn/against_baseline.json")"

step "4. Anyone with iris's astra.lock.json gets a result from its sha256: no flake, no evaluation, no key"
hex=$(nix eval --raw --impure --expr \
  "builtins.substring 7 64 (builtins.fromJSON (builtins.readFile ./iris/astra.lock.json)).$system.comparison.sha256")
path=$(nix-store --print-fixed-path sha256 "$hex" comparison.json)
echo "comparison's sha256 gives $path"
stranger=(--store "local?root=$demo/stranger-store" --option substituters "file://$demo/cache"
  --option trusted-public-keys "" --max-jobs 0 --no-link)
nix build "${stranger[@]}" "$path"
cat "$demo/stranger-store$path"
key=$(cd iris && nix eval --raw ".#legacyPackages.$system.results.baseline.comparison.outPath")
echo
echo "The same result by key, $key, from the same cache:"
if nix build "${stranger[@]}" "$key" 2>"$demo/by-key.log"; then
  echo "  fetched (unexpected)"
else
  echo "  refused: it's signed by a key this reader doesn't trust"
fi
