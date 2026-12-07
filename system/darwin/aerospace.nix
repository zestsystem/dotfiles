# AeroSpace tiling on the Mac, mirroring the niri keymap on the NixOS workstation
# (system/nixos/niri.nix). Mod is Option (alt) here: Cmd combos belong to macOS.
{ ... }:
let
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
          alt-enter = "exec-and-forget open -na kitty";
          alt-b = "exec-and-forget open -a 'Google Chrome'";

          # Windows: close, focus and move (vim keys and arrows)
          alt-q = "close";
          alt-h = "focus left";
          alt-j = "focus down";
          alt-k = "focus up";
          alt-l = "focus right";
          alt-left = "focus left";
          alt-down = "focus down";
          alt-up = "focus up";
          alt-right = "focus right";
          alt-shift-h = "move left";
          alt-shift-j = "move down";
          alt-shift-k = "move up";
          alt-shift-l = "move right";

          # Monitors
          alt-ctrl-h = "focus-monitor left";
          alt-ctrl-l = "focus-monitor right";
          alt-ctrl-shift-h = "move-node-to-monitor left";
          alt-ctrl-shift-l = "move-node-to-monitor right";

          # Workspaces
          alt-tab = "workspace-back-and-forth";

          # Sizing and layout (no preset widths in AeroSpace: alt-r flips the split instead)
          alt-r = "layout tiles horizontal vertical";
          alt-w = "layout accordion tiles";
          alt-f = "fullscreen";
          alt-minus = "resize smart -50";
          alt-equal = "resize smart +50";
          alt-v = "layout floating tiling";
        }
        // perWorkspace {
          key = n: "alt-${n}";
          cmd = n: "workspace ${n}";
        }
        // perWorkspace {
          key = n: "alt-shift-${n}";
          cmd = n: "move-node-to-workspace ${n}";
        };
    };
  };
}
