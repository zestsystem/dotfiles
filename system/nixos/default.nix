{ inputs }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.zestsystem;
  # Newer nixpkgs pin for fast-moving apps (and the kernel); unfree allowed like the system's.
  newer = import inputs.nixpkgs-linux {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
  };
in
{
  imports = [
    inputs.home-manager.nixosModules.home-manager
    ./keyring-unlock.nix
    ./niri.nix
    ./voxtype.nix
  ];

  options.zestsystem.username = lib.mkOption {
    type = lib.types.str;
    default = "mikeyim";
    description = "Existing login account that receives the shared dotfiles.";
  };
  options.zestsystem.hostName = lib.mkOption {
    type = lib.types.str;
    default = "workstation";
    description = "Machine name (also its Tailscale name, which on-pc connects to).";
  };
  options.zestsystem.swapFileGiB = lib.mkOption {
    type = lib.types.ints.unsigned;
    default = 32;
    description = "Swap file on the root disk, behind the compressed swap in memory. 0 for none.";
  };

  config = {
    # Keep disks, bootloader, stateVersion, and hardware in the installer config.
    nix.settings.experimental-features = [
      "nix-command"
      "flakes"
    ];
    # Store housekeeping: weekly cleanup of builds older than two weeks (newer generations stay
    # for rollback), identical files hard-linked as they land, and at most 20 boot entries.
    nix.gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
    };
    nix.settings.auto-optimise-store = true;
    boot.loader.systemd-boot.configurationLimit = lib.mkDefault 20;
    nixpkgs.config.allowUnfree = true;
    nixpkgs.overlays = [
      (import ../shared/overlays.nix)
      # The keyring aborts when a program leaves the bus right after asking for a session, and its replacement
      # starts locked, so every `gh` hangs until someone types the login password. Drop this once it's fixed upstream.
      (_final: prev: {
        gnome-keyring = prev.gnome-keyring.overrideAttrs (old: {
          patches = (old.patches or [ ]) ++ [ ./gnome-keyring-gone-caller.patch ];
        });
      })
    ];

    # Beats the installer's plain `networking.hostName` without needing an edit there.
    networking.hostName = lib.mkOverride 60 cfg.hostName;
    networking.networkmanager.enable = lib.mkDefault true;
    hardware.bluetooth = {
      enable = lib.mkDefault true;
      powerOnBoot = lib.mkDefault true;
      settings = {
        General = {
          FastConnectable = true;
          Experimental = true;
        };
        Policy = {
          AutoEnable = true;
          ReconnectAttempts = 7;
          ReconnectIntervals = "1,2,4,8,16,32,64";
        };
      };
      # Keep BLE HID mice (e.g. MX Anywhere 2) from timing out while idle overnight.
      input = {
        General = {
          UserspaceHID = true;
          IdleTimeout = 0;
        };
      };
    };
    # Keep USB BT controllers (Qualcomm WCN7850 0489:e11c / MT7927) awake — never autosuspend.
    boot.kernelParams = [ "btusb.enable_autosuspend=n" ];
    # Newest kernel from a newer nixpkgs pin: MT7927 (X870E onboard) Bluetooth needs Linux 7.1+,
    # and the main pin's newest kernel is older than that.
    boot.kernelPackages = lib.mkDefault newer.linuxPackages_latest;
    hardware.enableRedistributableFirmware = lib.mkDefault true;
    # MediaTek MT7927 (MT6639) Bluetooth on X870E boards: the driver is in Linux 7.1+, but its
    # firmware is not in linux-firmware yet (draft MR !946), so fetch it pinned by commit and hash.
    hardware.firmware = [
      (pkgs.runCommand "mt7927-bt-firmware" {
        src = pkgs.fetchurl {
          url = "https://gitlab.com/jetm/linux-firmware/-/raw/77ad2a92acf2ac3e5ea47432b43d925ff99db909/mediatek/mt7927/BT_RAM_CODE_MT6639_2_1_hdr.bin";
          sha256 = "669c5c99a0c59c85c1285d3d1b8b31915c2d31341a2244f4eddcbfd60ffbbc76";
        };
      } "install -Dm644 $src $out/lib/firmware/mediatek/mt7927/BT_RAM_CODE_MT6639_2_1_hdr.bin")
    ];
    # Room for a short memory peak: without swap the kernel kills something at once. Compressed swap in memory fills
    # first (up to a quarter of it), the slower file only after that.
    zramSwap = {
      enable = true;
      memoryPercent = 25;
    };
    swapDevices = lib.optional (cfg.swapFileGiB > 0) {
      device = "/var/lib/swapfile";
      size = cfg.swapFileGiB * 1024;
    };
    # Swap alone turns a kill into a frozen screen, so stop one process before it gets that far: under 5% memory
    # available and half the swap used. heavy-gate marks tests with a high oom_score_adj, so they go first; the
    # desktop and the agents are avoided.
    services.earlyoom = {
      enable = true;
      freeMemThreshold = 5;
      freeMemKillThreshold = 2;
      freeSwapThreshold = 50;
      freeSwapKillThreshold = 40;
      extraArgs = [
        "--avoid"
        "^(niri|gnome-shell|electron|node-MainThread|claude|codex|chrome|kitty|waybar|\\.Discord-wrappe)$"
      ];
    };
    # Always-on workstation: never sleep (GNOME would otherwise auto-suspend).
    systemd.sleep.settings.Sleep = {
      AllowSuspend = "no";
      AllowHibernation = "no";
      AllowHybridSleep = "no";
      AllowSuspendThenHibernate = "no";
    };
    services.displayManager.gdm.autoSuspend = false;
    # Private network with the Mac (and phone): sign in once with `sudo tailscale up --ssh` (on-pc uses Tailscale SSH).
    services.tailscale.enable = lib.mkDefault true;
    # Lets your own user (not just root) run `tailscale serve`, which T3 Code's "Tailscale HTTPS"
    # needs so the phone app can pair with the workstation over the tailnet.
    services.tailscale.extraSetFlags = [ "--operator=${cfg.username}" ];
    services.fwupd.enable = lib.mkDefault true;
    # Its one-shot metadata refresh can fail (network/LVFS) and made `nixos-rebuild switch` exit 4,
    # stopping `just update`; leave it to its timer instead of starting it on every switch.
    systemd.services.fwupd-refresh.restartIfChanged = false;
    services.libinput.enable = lib.mkDefault true;
    services.power-profiles-daemon.enable = lib.mkDefault true;
    services.displayManager.gdm.enable = lib.mkDefault true;
    services.desktopManager.gnome.enable = lib.mkDefault true;
    security.rtkit.enable = lib.mkDefault true;
    services.pipewire = {
      enable = lib.mkDefault true;
      alsa.enable = lib.mkDefault true;
      alsa.support32Bit = lib.mkDefault true;
      pulse.enable = lib.mkDefault true;
    };

    programs.zsh.enable = true;
    # Run prebuilt dynamically linked binaries, e.g. the native Claude Code install in ~/.local/bin.
    programs.nix-ld.enable = lib.mkDefault true;
    # Libraries Playwright's downloaded Chromium needs (UTC screen-library captures, design duels).
    programs.nix-ld.libraries = with pkgs; [
      glib
      nspr
      nss
      atk
      at-spi2-atk
      at-spi2-core
      dbus
      expat
      cups
      alsa-lib
      pango
      cairo
      libdrm
      libgbm
      libxkbcommon
      udev
      xorg.libX11
      xorg.libXcomposite
      xorg.libXdamage
      xorg.libXext
      xorg.libXfixes
      xorg.libXrandr
      xorg.libxcb
    ];
    # ~/.local/bin on every login shell's PATH, not just zsh's: T3 Code's SSH environments start
    # agents through `sh -lc`, which must find the native `claude` installed there.
    environment.localBinInPath = true;
    # Use Gemini CLI for Family A in `just review` so every PR gets a cross-vendor Gemini + Claude
    # check without requiring a Codex subscription (falls back to Claude stand-in if not signed in).
    environment.variables.UTC_REVIEW_FAMILY_A = "gemini";
    programs.steam.enable = lib.mkDefault true;
    # Docker instead of the Mac's OrbStack.
    virtualisation.docker.enable = lib.mkDefault true;
    # Prevent newly created Linux Docker veth interfaces from emitting IPv6 ADDRCONF netlink
    # events that trigger Chromium ERR_NETWORK_CHANGED during parallel isolated E2E runs.
    # Keep loopback IPv6 enabled (`lo`); NetworkManager still manages IPv6 on physical NICs.
    boot.kernel.sysctl."net.ipv6.conf.default.disable_ipv6" = 1;
    boot.kernel.sysctl."net.ipv6.conf.lo.disable_ipv6" = 0;
    programs.firefox.enable = true;
    users.users.${cfg.username} = {
      isNormalUser = true;
      home = "/home/${cfg.username}";
      extraGroups = [
        "wheel"
        "networkmanager"
        "docker"
      ];
      shell = pkgs.zsh;
    };
    environment.systemPackages = [
      (import ../shared/tmux-sessionizer.nix { inherit pkgs; })
      pkgs.nixfmt
      pkgs.rsync # on-pc mirrors projects here from the Mac
    ];

    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      backupFileExtension = "backup";
      users.${cfg.username} = {
        imports = [ (import ../shared/home-manager.nix { inherit inputs; }) ];
        home.packages = (import ../shared/home-manager-packages.nix { inherit pkgs; }) ++ [
          newer.codex
          # The Mac ships these; the claude-code hooks and bin scripts need them here too
          # (account-guard runs python3 on every tool call; worktree-sweep uses lsof).
          pkgs.python3
          pkgs.lsof
          pkgs.libnotify # notify-send, for the Notification hook (mako displays it)
          # Claude Code itself is the native self-updating install (claude-code.nix), not nixpkgs'.
          # Linux equivalents of the Mac workstation's apps and CLIs (iOS tooling stays on the Mac).
          # Fast-moving apps and AI CLIs come from `newer` (nixos-unstable, bumped daily by the
          # app-updates workflow), not the system's nixpkgs pin.
          # Temporary workaround for Discord 1.0.171 dropping legacyModulesUpdater before
          # nixos-unstable catches up to nixpkgs commit 6199c76f81 (which sets disableUpdater
          # and localModulesRoot in build_info.json). Safe no-op once upstream includes it.
          (newer.discord.override {
            unwrappedDiscord = newer.discord.unwrappedDiscord.overrideAttrs (old: {
              nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ newer.jq ];
              postInstall = (old.postInstall or "") + ''
                for app in $out/opt/*/; do
                  if ! jq -e '.localModulesRoot != null' "$app/resources/build_info.json" >/dev/null; then
                    jq --arg root "''${app}modules" '. + { disableUpdater: true, localModulesRoot: $root }' \
                      "$app/resources/build_info.json" > build_info.json
                    install -m444 build_info.json "$app/resources/build_info.json"
                  fi
                done
              '';
            });
          })
          # Chrome on Linux leaks org.bluez.Adapter1.StartDiscovery over the system D-Bus
          # (WebAuthn caBLE / Web Bluetooth), leaving `Discovering: yes` permanently and
          # suppressing Linux's passive BLE auto-connect scan for sleeping mice (MX Anywhere 2).
          # Blocking only the system bus keeps session-bus features (keyring, portals, Wayland)
          # intact while preventing Chrome from ever locking the Bluetooth adapter.
          (pkgs.symlinkJoin {
            name = "google-chrome-no-bt";
            paths = [ newer.google-chrome ];
            nativeBuildInputs = [ pkgs.makeWrapper ];
            postBuild = ''
              rm -rf "$out/bin" "$out/share/applications"
              mkdir -p "$out/bin" "$out/share/applications"
              makeWrapper "${newer.google-chrome}/bin/google-chrome-stable" "$out/bin/google-chrome-stable" \
                --set DBUS_SYSTEM_BUS_ADDRESS "unix:path=/nonexistent"
              ln -s google-chrome-stable "$out/bin/google-chrome"
              for f in "${newer.google-chrome}"/share/applications/*.desktop; do
                substitute "$f" "$out/share/applications/$(basename "$f")" \
                  --replace-fail "${newer.google-chrome}/bin/google-chrome-stable" "$out/bin/google-chrome-stable"
              done
            '';
          })
          newer.slack
          newer.code-cursor
          newer.android-studio
          newer.maestro
          newer.fastlane
          pkgs.rustup
          newer.pulumi-bin
          newer.terraform
          newer.stripe-cli
          newer.gemini-cli
          newer.opencode
          (import ../../pkgs/t3code.nix { pkgs = newer; })
        ];
        # `just update` / `just rebuild` from anywhere under ~ (just searches parent dirs for a justfile).
        home.file."justfile".text = ''
          # Pull the latest dotfiles from GitHub, then rebuild and switch.
          update:
              cd /etc/nixos && sudo nix flake update dotfiles --refresh
              sudo nixos-rebuild switch --flake /etc/nixos#workstation

          # Rebuild and switch without pulling new dotfiles.
          rebuild:
              sudo nixos-rebuild switch --flake /etc/nixos#workstation
        '';
      };
    };
  };
}
