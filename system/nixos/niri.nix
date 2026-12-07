# niri: scrollable-tiling Wayland session (pick "Niri" on the login screen; GNOME stays as a fallback).
# Same physical keys as the Mac's AeroSpace (system/darwin/aerospace.nix) on the Kinesis Advantage 360:
# window management is Ctrl+Alt (Ctrl+Option on the Mac, one left-thumb chord), so Super stays free
# like Cmd on the Mac, and bare Alt stays with tmux-tilish. Super does what Cmd does on the Mac:
# Super+Space launcher, Ctrl+Super+Q lock, Super+Shift+4/5 screenshots. Ctrl+Alt+Shift+/ lists all.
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
      modules-right = [ "cpu" "memory" "pulseaudio" "network" "bluetooth" "tray" ];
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
          Ctrl+Alt+Shift+Slash { show-hotkey-overlay; }

          // Apps
          Ctrl+Alt+Return hotkey-overlay-title="Terminal (kitty)" { spawn "kitty"; }
          Super+Space hotkey-overlay-title="App launcher" { spawn "fuzzel"; }
          Ctrl+Alt+B hotkey-overlay-title="Chrome" { spawn "google-chrome-stable"; }
          Ctrl+Alt+Shift+B hotkey-overlay-title="Firefox" { spawn "firefox"; }
          Ctrl+Alt+Super+1 hotkey-overlay-title="Claude (personal)" { spawn "claude-web-personal"; }
          Ctrl+Alt+Super+2 hotkey-overlay-title="Claude (UTC)" { spawn "claude-web-utc"; }
          Ctrl+Alt+Super+3 hotkey-overlay-title="Claude (Voidpet)" { spawn "claude-web-voidpet"; }
          Ctrl+Super+Q hotkey-overlay-title="Lock screen" { spawn "swaylock" "-f" "-c" "0f0015"; }

          // Windows: close, focus and move (vim keys and arrows)
          Ctrl+Alt+Q { close-window; }
          Ctrl+Alt+H { focus-column-left; }
          Ctrl+Alt+J { focus-window-or-workspace-down; }
          Ctrl+Alt+K { focus-window-or-workspace-up; }
          Ctrl+Alt+L { focus-column-right; }
          Ctrl+Alt+Left { focus-column-left; }
          Ctrl+Alt+Down { focus-window-or-workspace-down; }
          Ctrl+Alt+Up { focus-window-or-workspace-up; }
          Ctrl+Alt+Right { focus-column-right; }
          Ctrl+Alt+Shift+H { move-column-left; }
          Ctrl+Alt+Shift+J { move-window-down-or-to-workspace-down; }
          Ctrl+Alt+Shift+K { move-window-up-or-to-workspace-up; }
          Ctrl+Alt+Shift+L { move-column-right; }
          Ctrl+Alt+Home { focus-column-first; }
          Ctrl+Alt+End { focus-column-last; }

          // Monitors
          Ctrl+Alt+Super+H { focus-monitor-left; }
          Ctrl+Alt+Super+L { focus-monitor-right; }
          Ctrl+Alt+Super+Shift+H { move-column-to-monitor-left; }
          Ctrl+Alt+Super+Shift+L { move-column-to-monitor-right; }

          // Workspaces (vertical stack per monitor)
          Ctrl+Alt+1 { focus-workspace 1; }
          Ctrl+Alt+2 { focus-workspace 2; }
          Ctrl+Alt+3 { focus-workspace 3; }
          Ctrl+Alt+4 { focus-workspace 4; }
          Ctrl+Alt+5 { focus-workspace 5; }
          Ctrl+Alt+6 { focus-workspace 6; }
          Ctrl+Alt+7 { focus-workspace 7; }
          Ctrl+Alt+8 { focus-workspace 8; }
          Ctrl+Alt+9 { focus-workspace 9; }
          Ctrl+Alt+Shift+1 { move-column-to-workspace 1; }
          Ctrl+Alt+Shift+2 { move-column-to-workspace 2; }
          Ctrl+Alt+Shift+3 { move-column-to-workspace 3; }
          Ctrl+Alt+Shift+4 { move-column-to-workspace 4; }
          Ctrl+Alt+Shift+5 { move-column-to-workspace 5; }
          Ctrl+Alt+Shift+6 { move-column-to-workspace 6; }
          Ctrl+Alt+Shift+7 { move-column-to-workspace 7; }
          Ctrl+Alt+Shift+8 { move-column-to-workspace 8; }
          Ctrl+Alt+Shift+9 { move-column-to-workspace 9; }
          Ctrl+Alt+Tab { focus-workspace-previous; }
          Ctrl+Alt+O repeat=false { toggle-overview; }

          // Sizing and layout
          Ctrl+Alt+R { switch-preset-column-width; }
          Ctrl+Alt+F { maximize-column; }
          Ctrl+Alt+Shift+F { fullscreen-window; }
          Ctrl+Alt+C { center-column; }
          Ctrl+Alt+Minus { set-column-width "-10%"; }
          Ctrl+Alt+Equal { set-column-width "+10%"; }
          Ctrl+Alt+Shift+Minus { set-window-height "-10%"; }
          Ctrl+Alt+Shift+Equal { set-window-height "+10%"; }
          Ctrl+Alt+BracketLeft { consume-or-expel-window-left; }
          Ctrl+Alt+BracketRight { consume-or-expel-window-right; }
          Ctrl+Alt+W { toggle-column-tabbed-display; }
          Ctrl+Alt+V { toggle-window-floating; }
          Ctrl+Alt+Shift+V { switch-focus-between-floating-and-tiling; }

          // Screenshots (saved to ~/Pictures/Screenshots and copied)
          Print { screenshot; }
          Super+Shift+4 { screenshot; }
          Super+Shift+5 { screenshot; }
          Ctrl+Print { screenshot-screen; }
          Super+Shift+3 { screenshot-screen; }
          Alt+Print { screenshot-window; }

          // Media and volume
          XF86AudioRaiseVolume allow-when-locked=true { spawn "wpctl" "set-volume" "-l" "1.0" "@DEFAULT_AUDIO_SINK@" "5%+"; }
          XF86AudioLowerVolume allow-when-locked=true { spawn "wpctl" "set-volume" "@DEFAULT_AUDIO_SINK@" "5%-"; }
          XF86AudioMute allow-when-locked=true { spawn "wpctl" "set-mute" "@DEFAULT_AUDIO_SINK@" "toggle"; }
          XF86AudioPlay allow-when-locked=true { spawn "playerctl" "play-pause"; }
          XF86AudioNext allow-when-locked=true { spawn "playerctl" "next"; }
          XF86AudioPrev allow-when-locked=true { spawn "playerctl" "previous"; }

          // Session
          Ctrl+Alt+Escape allow-inhibiting=false { toggle-keyboard-shortcuts-inhibit; }
          Ctrl+Alt+Shift+P { power-off-monitors; }
          Ctrl+Alt+Shift+E { quit; }
      }
    '';
  };
}
