# AeroSpace tiling on the Mac, mirroring the niri keymap on the NixOS workstation
# (system/nixos/niri.nix). Mod is Ctrl+Option here (one thumb chord on the Kinesis 360): Cmd combos
# belong to macOS, and bare Option+hjkl/1-9/Enter belong to tmux-tilish inside kitty.
{ ... }:
let
  m = "ctrl-alt";
  workspaces = map toString [ 1 2 3 4 5 6 7 8 9 ];
  perWorkspace =
    f: builtins.listToAttrs (map (n: { name = f.key n; value = f.cmd n; }) workspaces);
in
{
  services.aerospace = {
    enable = true;
    settings = {
      enable-normalization-flatten-containers = true;
      enable-normalization-opposite-orientation-for-nested-containers = true;
      accordion-padding = 30;
      default-root-container-layout = "tiles";
      default-root-container-orientation = "auto";
      on-focused-monitor-changed = [ "move-mouse monitor-lazy-center" ];
      gaps = {
        inner.horizontal = 8;
        inner.vertical = 8;
        outer.left = 8;
        outer.right = 8;
        outer.top = 8;
        outer.bottom = 8;
      };
      mode.main.binding =
        {
          # Apps
          "${m}-enter" = "exec-and-forget open -na kitty";
          "${m}-b" = "exec-and-forget open -a 'Google Chrome'";

          # Windows: close, focus and move (vim keys and arrows)
          "${m}-q" = "close";
          "${m}-h" = "focus left";
          "${m}-j" = "focus down";
          "${m}-k" = "focus up";
          "${m}-l" = "focus right";
          "${m}-left" = "focus left";
          "${m}-down" = "focus down";
          "${m}-up" = "focus up";
          "${m}-right" = "focus right";
          "${m}-shift-h" = "move left";
          "${m}-shift-j" = "move down";
          "${m}-shift-k" = "move up";
          "${m}-shift-l" = "move right";

          # Monitors
          "${m}-cmd-h" = "focus-monitor left";
          "${m}-cmd-l" = "focus-monitor right";
          "${m}-cmd-shift-h" = "move-node-to-monitor left";
          "${m}-cmd-shift-l" = "move-node-to-monitor right";

          # Workspaces
          "${m}-tab" = "workspace-back-and-forth";

          # Sizing and layout (no preset widths in AeroSpace: Mod-r flips the split instead)
          "${m}-r" = "layout tiles horizontal vertical";
          "${m}-w" = "layout accordion tiles";
          "${m}-f" = "fullscreen";
          "${m}-minus" = "resize smart -50";
          "${m}-equal" = "resize smart +50";
          "${m}-v" = "layout floating tiling";
        }
        // perWorkspace {
          key = n: "${m}-${n}";
          cmd = n: "workspace ${n}";
        }
        // perWorkspace {
          key = n: "${m}-shift-${n}";
          cmd = n: "move-node-to-workspace ${n}";
        };
    };
  };
}
