# T3 Code ahead of nixpkgs (which still ships 0.1.8): nixpkgs' own recipe, newer release.
# To bump: set version, the source hash (`nix hash path` of the tag's tree, or let a build print it),
# and set pnpmHash and cargoHash to lib.fakeHash; scripts/update-apps.sh fills both in.
{ pkgs }:
let
  version = "0.1.14";
  srcHash = "sha256-sR8dtnMN4GgSDIxpHf184n5LmclPPLGXsw+twSI/IlE=";
  pnpmHash = "sha256-OOWOuXgI5fEcdAF+SjJnJW5waKB9vMxHHYk1JtesL1o=";
  # The resource-monitor sidecar's Rust crates (same source tree, own fingerprint).
  cargoHash = "sha256-QartZALjE2BxgfKcV3CJjtG6oSNE/Vcbz2ESx1UrRbk=";

  unwrapped = pkgs.t3code.unwrapped.overrideAttrs (
    final: prev: {
      inherit version;
      src = pkgs.fetchFromGitHub {
        owner = "pingdotgg";
        repo = "t3code";
        tag = "v${version}";
        hash = srcHash;
      };
      pnpmDeps = pkgs.fetchPnpmDeps {
        pnpm = pkgs.pnpm_12;
        inherit (final)
          pname
          version
          src
          pnpmWorkspaces
          ;
        fetcherVersion = 5;
        hash = pnpmHash;
      };
    }
  );
  resourceMonitor = pkgs.rustPlatform.buildRustPackage {
    pname = "t3code-resource-monitor";
    inherit version cargoHash;
    inherit (unwrapped) src;
    sourceRoot = "${unwrapped.src.name}/native/resource-monitor";
    meta.mainProgram = "t3-resource-monitor";
  };
in
pkgs.t3code.override {
  t3code-unwrapped = unwrapped;
  t3code-resource-monitor = resourceMonitor;
}
