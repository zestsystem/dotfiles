#!/usr/bin/env bash
# Evaluate the Mac (nix-darwin) and PC (NixOS) systems; fails on any evaluation error.
# Used by the core-bump workflow before a nixpkgs / home-manager / nix-darwin bump lands.
set -euo pipefail
cd "$(dirname "$0")/.."
echo "== Mac (work-darwin)"
nix eval --raw .#darwinConfigurations.work-darwin.system.drvPath
echo
echo "== PC (workstation, as templates/workstation builds it)"
nix eval --impure --raw --expr '
  let f = builtins.getFlake (toString ./.); in
  (f.inputs.nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    modules = [
      f.nixosModules.default
      {
        zestsystem.username = "mikeyim";
        users.users.mikeyim = { isNormalUser = true; group = "users"; };
        fileSystems."/" = { device = "/dev/disk/by-label/nixos"; fsType = "ext4"; };
        boot.loader.systemd-boot.enable = true;
        system.stateVersion = "25.11";
      }
    ];
  }).config.system.build.toplevel.drvPath'
echo
