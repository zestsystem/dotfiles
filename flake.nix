{
  description = "Development packages and systems for Zestsystem";

  inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";
    darwin.inputs.nixpkgs.follows = "nixpkgs";
    darwin.url = "github:lnl7/nix-darwin";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    home-manager.url = "github:nix-community/home-manager";
    mac-app-util.url = "github:hraban/mac-app-util";
    nixpkgs.url = "github:NixOS/nixpkgs/master";
    # Node 22.23.4 security floor (2026-10-23, CVE-2026-111497 Brotli RCE) without bumping all of nixpkgs.
    nixpkgs-node.url = "github:NixOS/nixpkgs/3a740d481af408c8a587d626516e1a96e80d0375";
    # NixOS kernel only: Linux 7.1+ is needed for the MT7927 Bluetooth on the X870E workstation.
    nixpkgs-linux.url = "github:NixOS/nixpkgs/c555305170f8bdcc9d420912c04cdf3d6d61d08c";
    zestsystem-nvim.url = "github:zestsystem/zestsystem.nvim";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    let
      systems = import ./system { inherit inputs; };
    in
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
        "x86_64-darwin"
      ];
      perSystem =
        {
          config,
          self',
          inputs',
          pkgs,
          system,
          ...
        }:
        {
          packages = {
            zestsystem-nvim = pkgs.vimUtils.buildVimPlugin {
              name = "Zestsystem";
              src = inputs.zestsystem-nvim;
            };
          };
        };

      flake = {
        nixosModules.default = import ./system/nixos { inherit inputs; };
        templates.workstation = {
          path = ./templates/workstation;
          description = "Add shared dotfiles to the installed NixOS workstation";
        };
        darwinConfigurations = {
          work-darwin = systems.mkDarwin {
            system = "aarch64-darwin";
            username = "mikeyim";
          };
        };
      };
    };
}
