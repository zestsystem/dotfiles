# niri: scrollable-tiling Wayland session (pick "Niri" on the login screen; GNOME stays as a fallback).
# Keymap (Mod = Super) is meant to match the Mac's AeroSpace bindings (Mod = Cmd+Alt there).
# Mod+Shift+/ shows every binding on screen.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  user = config.zestsystem.username;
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
    ];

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

      spawn-at-startup "waybar"
      spawn-at-startup "mako"
      // Screens off after 15 idle minutes; the machine itself never sleeps.
      spawn-at-startup "swayidle" "-w" "timeout" "900" "niri msg action power-off-monitors"

      binds {
          Mod+Shift+Slash { show-hotkey-overlay; }

          // Apps
          Mod+Return hotkey-overlay-title="Terminal (kitty)" { spawn "kitty"; }
          Mod+Space hotkey-overlay-title="App launcher" { spawn "fuzzel"; }
          Mod+B hotkey-overlay-title="Chrome" { spawn "google-chrome-stable"; }
          Mod+Shift+B hotkey-overlay-title="Firefox" { spawn "firefox"; }
          Mod+Alt+1 hotkey-overlay-title="Claude (personal)" { spawn "claude-web-personal"; }
          Mod+Alt+2 hotkey-overlay-title="Claude (UTC)" { spawn "claude-web-utc"; }
          Mod+Alt+3 hotkey-overlay-title="Claude (Voidpet)" { spawn "claude-web-voidpet"; }
          Mod+Alt+L hotkey-overlay-title="Lock screen" { spawn "swaylock" "-f" "-c" "0f0015"; }

          // Windows: close, focus and move (vim keys and arrows)
          Mod+Q { close-window; }
          Mod+H { focus-column-left; }
          Mod+J { focus-window-or-workspace-down; }
          Mod+K { focus-window-or-workspace-up; }
          Mod+L { focus-column-right; }
          Mod+Left { focus-column-left; }
          Mod+Down { focus-window-or-workspace-down; }
          Mod+Up { focus-window-or-workspace-up; }
          Mod+Right { focus-column-right; }
          Mod+Shift+H { move-column-left; }
          Mod+Shift+J { move-window-down-or-to-workspace-down; }
          Mod+Shift+K { move-window-up-or-to-workspace-up; }
          Mod+Shift+L { move-column-right; }
          Mod+Home { focus-column-first; }
          Mod+End { focus-column-last; }

          // Monitors
          Mod+Ctrl+H { focus-monitor-left; }
          Mod+Ctrl+L { focus-monitor-right; }
          Mod+Ctrl+Shift+H { move-column-to-monitor-left; }
          Mod+Ctrl+Shift+L { move-column-to-monitor-right; }

          // Workspaces (vertical stack per monitor)
          Mod+1 { focus-workspace 1; }
          Mod+2 { focus-workspace 2; }
          Mod+3 { focus-workspace 3; }
          Mod+4 { focus-workspace 4; }
          Mod+5 { focus-workspace 5; }
          Mod+6 { focus-workspace 6; }
          Mod+7 { focus-workspace 7; }
          Mod+8 { focus-workspace 8; }
          Mod+9 { focus-workspace 9; }
          Mod+Shift+1 { move-column-to-workspace 1; }
          Mod+Shift+2 { move-column-to-workspace 2; }
          Mod+Shift+3 { move-column-to-workspace 3; }
          Mod+Shift+4 { move-column-to-workspace 4; }
          Mod+Shift+5 { move-column-to-workspace 5; }
          Mod+Shift+6 { move-column-to-workspace 6; }
          Mod+Shift+7 { move-column-to-workspace 7; }
          Mod+Shift+8 { move-column-to-workspace 8; }
          Mod+Shift+9 { move-column-to-workspace 9; }
          Mod+Tab { focus-workspace-previous; }
          Mod+O repeat=false { toggle-overview; }

          // Sizing and layout
          Mod+R { switch-preset-column-width; }
          Mod+F { maximize-column; }
          Mod+Shift+F { fullscreen-window; }
          Mod+C { center-column; }
          Mod+Minus { set-column-width "-10%"; }
          Mod+Equal { set-column-width "+10%"; }
          Mod+Shift+Minus { set-window-height "-10%"; }
          Mod+Shift+Equal { set-window-height "+10%"; }
          Mod+BracketLeft { consume-or-expel-window-left; }
          Mod+BracketRight { consume-or-expel-window-right; }
          Mod+W { toggle-column-tabbed-display; }
          Mod+V { toggle-window-floating; }
          Mod+Shift+V { switch-focus-between-floating-and-tiling; }

          // Screenshots (saved to ~/Pictures/Screenshots and copied)
          Print { screenshot; }
          Mod+Shift+S { screenshot; }
          Ctrl+Print { screenshot-screen; }
          Alt+Print { screenshot-window; }

          // Media and volume
          XF86AudioRaiseVolume allow-when-locked=true { spawn "wpctl" "set-volume" "-l" "1.0" "@DEFAULT_AUDIO_SINK@" "5%+"; }
          XF86AudioLowerVolume allow-when-locked=true { spawn "wpctl" "set-volume" "@DEFAULT_AUDIO_SINK@" "5%-"; }
          XF86AudioMute allow-when-locked=true { spawn "wpctl" "set-mute" "@DEFAULT_AUDIO_SINK@" "toggle"; }
          XF86AudioPlay allow-when-locked=true { spawn "playerctl" "play-pause"; }
          XF86AudioNext allow-when-locked=true { spawn "playerctl" "next"; }
          XF86AudioPrev allow-when-locked=true { spawn "playerctl" "previous"; }

          // Session
          Mod+Escape allow-inhibiting=false { toggle-keyboard-shortcuts-inhibit; }
          Mod+Shift+P { power-off-monitors; }
          Mod+Shift+E { quit; }
      }
    '';
  };
}
