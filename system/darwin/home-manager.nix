{ inputs }:
{ pkgs, ... }:
let
  shared-config = import ../shared/home-manager.nix { inherit inputs; };
  channelNode = pkgs.nodejs_22;
  # Security floor: use the channel's Node once it reaches 22.23.4, else the pinned patched build.
  nodejs =
    if pkgs.lib.versionAtLeast channelNode.version "22.23.4" then
      channelNode
    else
      inputs.nixpkgs-node.legacyPackages.${pkgs.stdenv.hostPlatform.system}.nodejs_22;
  shared-packages = import ../shared/home-manager-packages.nix { inherit pkgs nodejs; };
in
{
  imports = [ shared-config ];

  home.packages = shared-packages;
  # mac-app-util's SBCL runtime fails to start on this Mac ("failed to allocate 1048576 bytes at
  # 0x300100000"), which fails the Home Manager activation too; skip its trampolines here as well.
  targets.darwin.mac-app-util.enable = false;
}
