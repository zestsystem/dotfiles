#!/usr/bin/env bash
# Bring pkgs/t3code.nix and pkgs/antigravity.json to the newest upstream releases.
# Run by .github/workflows/app-updates.yml; needs nix, jq, curl and gh (GH_TOKEN).
set -euo pipefail
cd "$(dirname "$0")/.."

pin_expr='let f = builtins.getFlake (toString ./.); pkgs = import f.inputs.nixpkgs-linux { system = "x86_64-linux"; config.allowUnfree = true; }; in '

# --- Fast-moving apps (Chrome, Discord, Cursor, AI CLIs, kernel) --------------
nix flake update nixpkgs-linux

# --- T3 Code ---------------------------------------------------------------
t3=pkgs/t3code.nix
latest=$(gh api repos/pingdotgg/t3code/releases/latest --jq .tag_name)
latest=${latest#v}
current=$(sed -n 's/^  version = "\(.*\)";/\1/p' "$t3")
if [ "$latest" != "$current" ]; then
  src=$(nix flake prefetch --json "github:pingdotgg/t3code/v$latest" | jq -r .hash)
  sed -i "s|^  version = \".*\";|  version = \"$latest\";|; s|^  srcHash = \".*\";|  srcHash = \"$src\";|; s|^  pnpmHash = .*;|  pnpmHash = pkgs.lib.fakeHash;|; s|^  cargoHash = .*;|  cargoHash = pkgs.lib.fakeHash;|" "$t3"
  echo "t3code: $current -> $latest"
fi
# Recompute both dependency hashes every run: a newer nixpkgs (pnpm, cargo) can change them.
sed -i "s|^  pnpmHash = .*;|  pnpmHash = pkgs.lib.fakeHash;|; s|^  cargoHash = .*;|  cargoHash = pkgs.lib.fakeHash;|" "$t3"
if grep -q 'pnpmHash = pkgs.lib.fakeHash;' "$t3"; then
  # The build fails by design (placeholder hash) and prints the real one as "got: sha256-...".
  out=$(nix build --no-link --impure --expr "$pin_expr (import ./$t3 { inherit pkgs; }).unwrapped.pnpmDeps" 2>&1) || true
  got=$(sed -n 's/.*got: *\(sha256-[A-Za-z0-9+/=]*\).*/\1/p' <<<"$out" | head -n 1)
  [ -n "$got" ] || { echo "t3code: could not get the pnpm deps hash:" >&2; tail -n 40 <<<"$out" >&2; exit 1; }
  sed -i "s|^  pnpmHash = .*;|  pnpmHash = \"$got\";|" "$t3"
  echo "t3code: pnpm deps $got"
fi

if grep -q 'cargoHash = pkgs.lib.fakeHash;' "$t3"; then
  out=$(nix build --no-link --impure --expr "$pin_expr (import ./$t3 { inherit pkgs; }).resourceMonitor.cargoDeps" 2>&1) || true
  got=$(sed -n 's/.*got: *\(sha256-[A-Za-z0-9+/=]*\).*/\1/p' <<<"$out" | head -n 1)
  [ -n "$got" ] || { echo "t3code: could not get the cargo hash:" >&2; tail -n 40 <<<"$out" >&2; exit 1; }
  sed -i "s|^  cargoHash = .*;|  cargoHash = \"$got\";|" "$t3"
  echo "t3code: cargo deps $got"
fi

# --- Antigravity IDE ---------------------------------------------------------
ag=pkgs/antigravity.json
info=$(curl -fsSL https://antigravity-ide-auto-updater-974169037036.us-central1.run.app/api/update/linux-x64/stable/latest)
url=$(jq -r .url <<<"$info" | sed 's/ /%20/g')
version=$(sed -n 's|.*/antigravity/stable/\([0-9.]*\)-[0-9]*/.*|\1|p' <<<"$url")
sha=$(jq -r .sha256hash <<<"$info")
[ -n "$version" ] && [ -n "$sha" ] || { echo "antigravity: unexpected update response" >&2; exit 1; }
if [ "$version" != "$(jq -r .version "$ag")" ]; then
  jq -n --arg v "$version" --arg u "$url" --arg s "$sha" '{version: $v, url: $u, sha256: $s}' > "$ag"
  echo "antigravity: -> $version"
fi
