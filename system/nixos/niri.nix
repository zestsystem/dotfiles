# niri: scrollable-tiling Wayland session (pick "Niri" on the login screen; GNOME stays as a fallback).
# Window management is Hyper (Ctrl+Alt+Shift+Super), one Kinesis thumb key, with the same letters as
# AeroSpace on the Mac. Nothing else uses Hyper, so tmux (Ctrl+A), tilish (Alt), Neovim (Space) and
# Super (= Cmd on the Mac: Super+Space launcher, Ctrl+Super+Q lock, Super+Shift+3/4/5) stay free.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  user = config.zestsystem.username;
  # Drop the image in the repo as wallpapers/current (any format swaybg reads: jpg, png, webp).
  # Without it, put one at ~/.local/share/wallpaper by hand; either way that path is what's shown.
  wallpaperSrc = ../../wallpapers/current;
in
{
  programs.niri.enable = lib.mkDefault true;
  # swaylock needs a PAM service to check the password.
  security.pam.services.swaylock = { };
  # Electron/Chromium apps (Slack, Discord, Cursor, Chrome) run as native Wayland windows.
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  home-manager.users.${user} = {
    home.packages = [
      pkgs.fuzzel # app launcher
      pkgs.waybar # status bar
      pkgs.mako # notifications
      pkgs.swaylock
      pkgs.swayidle
      pkgs.xwayland-satellite # X11 apps (Steam, older apps); niri starts it on demand
      pkgs.playerctl
      pkgs.brightnessctl
      pkgs.swaybg # wallpaper
    ];

    xdg.dataFile."wallpaper" = lib.mkIf (builtins.pathExists wallpaperSrc) { source = wallpaperSrc; };
    # GNOME's own idle suspend can't happen (systemd sleep is off) but still warns; turn it off.
    dconf.settings."org/gnome/settings-daemon/plugins/power" = {
      sleep-inactive-ac-type = "nothing";
      sleep-inactive-battery-type = "nothing";
    };
    # Same image behind the GNOME fallback session.
    dconf.settings."org/gnome/desktop/background" = {
      picture-uri = "file:///home/${user}/.local/share/wallpaper";
      picture-uri-dark = "file:///home/${user}/.local/share/wallpaper";
      picture-options = "zoom";
    };

    xdg.configFile."waybar/config.jsonc".text = builtins.toJSON {
      layer = "top";
      position = "top";
      height = 28;
      modules-left = [ "niri/workspaces" "niri/window" ];
      modules-center = [ "clock" ];
      modules-right = [ "custom/voxtype" "cpu" "memory" "pulseaudio" "network" "bluetooth" "tray" ];
      clock.format = "{:%a %b %d  %H:%M}";
      cpu.format = "CPU {usage}%";
      memory.format = "RAM {percentage}%";
      network = {
        format-ethernet = "LAN";
        format-wifi = "WiFi {signalStrength}%";
        format-disconnected = "offline";
      };
      pulseaudio = {
        format = "VOL {volume}%";
        format-muted = "MUTED";
      };
      bluetooth.format = "BT {status}";
      # Shows whether dictation is idle, recording or transcribing; click toggles it.
      "custom/voxtype" = {
        exec = "voxtype status --follow --format json --icon-theme text";
        return-type = "json";
        restart-interval = 5;
        on-click = "voxtype record toggle";
      };
    };

    xdg.configFile."niri/config.kdl".text = ''
      input {
          keyboard {
              xkb {
                  layout "us"
              }
              repeat-delay 250
              repeat-rate 40
          }
          mouse {
              accel-profile "flat"
          }
          warp-mouse-to-focus
      }

      layout {
          gaps 8
          center-focused-column "never"
          preset-column-widths {
              proportion 0.33333
              proportion 0.5
              proportion 0.66667
          }
          default-column-width { proportion 0.5; }
          focus-ring {
              width 2
              active-color "#c6a0f6"
              inactive-color "#1e2030"
          }
      }

      prefer-no-csd
      hotkey-overlay {
          skip-at-startup
      }
      screenshot-path "~/Pictures/Screenshots/Screenshot %Y-%m-%d %H-%M-%S.png"

      spawn-at-startup "swaybg" "-m" "fill" "-c" "#0f0015" "-i" "/home/${user}/.local/share/wallpaper"
      spawn-at-startup "waybar"
      spawn-at-startup "mako"
      // Screens off after 15 idle minutes; the machine itself never sleeps.
      spawn-at-startup "swayidle" "-w" "timeout" "900" "niri msg action power-off-monitors"

      binds {
          // Hyper = Ctrl+Alt+Shift+Super, sent by one Kinesis thumb key (left Home). Same letters as
          // AeroSpace on the Mac (system/darwin/aerospace.nix). Hyper+/ lists every binding.
          Ctrl+Alt+Shift+Super+Slash { show-hotkey-overlay; }

          // Apps
          Ctrl+Alt+Shift+Super+T hotkey-overlay-title="Terminal (kitty)" { spawn "kitty"; }
          Ctrl+Alt+Shift+Super+B hotkey-overlay-title="Chrome" { spawn "google-chrome-stable"; }
          Ctrl+Alt+Shift+Super+C hotkey-overlay-title="Claude (personal)" { spawn "claude-web-personal"; }
          Ctrl+Alt+Shift+Super+A hotkey-overlay-title="T3 Code (AI)" { spawn "t3code-desktop"; }
          Super+Space hotkey-overlay-title="App launcher" { spawn "fuzzel"; }
          Ctrl+Super+Q hotkey-overlay-title="Lock screen" { spawn "swaylock" "-f" "-c" "0f0015"; }

          // Voice dictation (voxtype.nix): press to talk, press again to type it at the cursor
          Ctrl+Alt+Shift+Super+D repeat=false hotkey-overlay-title="Dictate: start/stop" { spawn "voxtype" "record" "toggle"; }
          Ctrl+Alt+Shift+Super+X repeat=false hotkey-overlay-title="Dictate: cancel" { spawn "voxtype" "record" "cancel"; }

          // Windows: focus with H/J/K/L, move with the row above (Y/U/I/O)
          Ctrl+Alt+Shift+Super+Q { close-window; }
          Ctrl+Alt+Shift+Super+H { focus-column-left; }
          Ctrl+Alt+Shift+Super+J { focus-window-or-workspace-down; }
          Ctrl+Alt+Shift+Super+K { focus-window-or-workspace-up; }
          Ctrl+Alt+Shift+Super+L { focus-column-right; }
          Ctrl+Alt+Shift+Super+Y { move-column-left; }
          Ctrl+Alt+Shift+Super+U { move-window-down-or-to-workspace-down; }
          Ctrl+Alt+Shift+Super+I { move-window-up-or-to-workspace-up; }
          Ctrl+Alt+Shift+Super+O { move-column-right; }
          Ctrl+Alt+Shift+Super+Left { focus-monitor-left; }
          Ctrl+Alt+Shift+Super+Right { focus-monitor-right; }

          // Workspaces: N/P like tmux, Ctrl+arrows like macOS Spaces, Ctrl+Up like Mission Control
          Ctrl+Alt+Shift+Super+N { focus-workspace-down; }
          Ctrl+Alt+Shift+Super+P { focus-workspace-up; }
          Ctrl+Alt+Shift+Super+BracketRight { move-column-to-workspace-down; }
          Ctrl+Alt+Shift+Super+BracketLeft { move-column-to-workspace-up; }
          Ctrl+Alt+Shift+Super+Tab { focus-workspace-previous; }
          Ctrl+Alt+Shift+Super+1 { focus-workspace 1; }
          Ctrl+Alt+Shift+Super+2 { focus-workspace 2; }
          Ctrl+Alt+Shift+Super+3 { focus-workspace 3; }
          Ctrl+Alt+Shift+Super+4 { focus-workspace 4; }
          Ctrl+Alt+Shift+Super+5 { focus-workspace 5; }
          Ctrl+Alt+Shift+Super+6 { focus-workspace 6; }
          Ctrl+Alt+Shift+Super+7 { focus-workspace 7; }
          Ctrl+Alt+Shift+Super+8 { focus-workspace 8; }
          Ctrl+Alt+Shift+Super+9 { focus-workspace 9; }
          Ctrl+Right { focus-workspace-down; }
          Ctrl+Left { focus-workspace-up; }
          Ctrl+Shift+Right { move-column-to-workspace-down; }
          Ctrl+Shift+Left { move-column-to-workspace-up; }
          Ctrl+Up repeat=false { toggle-overview; }

          // Sizing and layout
          Ctrl+Alt+Shift+Super+R { switch-preset-column-width; }
          Ctrl+Alt+Shift+Super+F { maximize-column; }
          Ctrl+Alt+Shift+Super+Return { fullscreen-window; }
          Ctrl+Alt+Shift+Super+Minus { set-column-width "-10%"; }
          Ctrl+Alt+Shift+Super+Equal { set-column-width "+10%"; }
          Ctrl+Alt+Shift+Super+W { toggle-column-tabbed-display; }
          Ctrl+Alt+Shift+Super+V { toggle-window-floating; }

          // Screenshots, like macOS (saved to ~/Pictures/Screenshots and copied)
          Print { screenshot; }
          Super+Shift+3 { screenshot-screen; }
          Super+Shift+4 { screenshot; }
          Super+Shift+5 { screenshot; }
          Alt+Print { screenshot-window; }

          // Media and volume
          XF86AudioRaiseVolume allow-when-locked=true { spawn "wpctl" "set-volume" "-l" "1.0" "@DEFAULT_AUDIO_SINK@" "5%+"; }
          XF86AudioLowerVolume allow-when-locked=true { spawn "wpctl" "set-volume" "@DEFAULT_AUDIO_SINK@" "5%-"; }
          XF86AudioMute allow-when-locked=true { spawn "wpctl" "set-mute" "@DEFAULT_AUDIO_SINK@" "toggle"; }
          XF86AudioPlay allow-when-locked=true { spawn "playerctl" "play-pause"; }
          XF86AudioNext allow-when-locked=true { spawn "playerctl" "next"; }
          XF86AudioPrev allow-when-locked=true { spawn "playerctl" "previous"; }

          // Session (Super+Shift+Q logs out, like Cmd+Shift+Q on the Mac)
          Ctrl+Alt+Shift+Super+Escape allow-inhibiting=false { toggle-keyboard-shortcuts-inhibit; }
          Super+Shift+Q { quit; }
      }
    '';
  };
}
