# T3 Code ahead of nixpkgs (which still ships 0.1.8): nixpkgs' own recipe, newer release.
# To bump: set version, the source hash (`nix hash path` of the tag's tree, or let a build print it),
# and set pnpmHash to lib.fakeHash once; the first build fails printing "got: sha256-…" for it.
{ pkgs }:
let
  version = "0.1.14";
  srcHash = "sha256-sR8dtnMN4GgSDIxpHf184n5LmclPPLGXsw+twSI/IlE=";
  pnpmHash = "sha256-OOWOuXgI5fEcdAF+SjJnJW5waKB9vMxHHYk1JtesL1o=";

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
in
pkgs.t3code.override { t3code-unwrapped = unwrapped; }
