{ system, username }:
{ pkgs, ... }:
let
  shared-overlays = import ../shared/overlays.nix;
  tmux-sessionizer = import ../shared/tmux-sessionizer.nix { inherit pkgs; };
in
{
  imports = [ ./aerospace.nix ];

  nix = {
    package = pkgs.lix;
    # Store housekeeping: weekly cleanup of builds older than two weeks, then a weekly dedupe
    # (auto-optimise-store stays off on macOS, where it can corrupt the store).
    gc = {
      automatic = true;
      interval = [ { Weekday = 0; Hour = 3; Minute = 17; } ];
      options = "--delete-older-than 14d";
    };
    optimise = {
      automatic = true;
      interval = [ { Weekday = 0; Hour = 4; Minute = 17; } ];
    };
    settings = {
      auto-optimise-store = false;
      builders-use-substitutes = true;
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      ssl-cert-file = "/etc/ssl/cert.pem";
      substituters = [
        "https://nix-community.cachix.org"
      ];
      trusted-public-keys = [
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      ];
      trusted-users = [
        "@admin"
        "@wheel"
        username
      ];
      warn-dirty = false;
    };
    enable = true;
  };

  # Per-user options (AeroSpace, defaults) apply to this user now that activation runs as root.
  system.primaryUser = username;
  # mac-app-util's root post-activation step (an SBCL program) dies with "failed to allocate
  # 1048576 bytes at 0x300100000" on this Mac, failing every switch at the very end. Skip the
  # system-level trampolines; Home Manager's per-user ones are unaffected.
  services.mac-app-util.enable = false;

  nixpkgs = {
    config.allowUnfree = true;
    config.allowUnsupportedSystem = true;
    config.allowBroken = true;
    hostPlatform = system;
    overlays = [ shared-overlays ];
  };

  environment.systemPackages = [
    tmux-sessionizer
    pkgs.nixfmt
  ];

  environment.etc = {
    "nix/nix.conf".knownSha256Hashes = [
      "daa9d824601c088f52de3da176e14328ba41e7be3eb450fdf8b93c86f236f722"
    ];
    bashrc.knownSha256Hashes = [
      "4e8f7aa087f0955fb6012fe07bfa2bdb770225f16f0ab4fe71a21f0f0f311d3a"
    ];
    zshrc.knownSha256Hashes = [
      "946d120e490c6aa89a8a07ab80ecfc8717336e4edcc8741f939fb6606d553239"
    ];
    "ssl/certs/ca-certificates.crt".knownSha256Hashes = [
      "9dae8d76e55cb08991f2b672d58999ea15560d910759c16b544f843bdffbb994"
    ];
  };

  programs = {
    zsh.enable = true;
  };

  ids.gids.nixbld = 350;

  system.stateVersion = 4;

  users.users.${username}.home = "/Users/${username}";
}
