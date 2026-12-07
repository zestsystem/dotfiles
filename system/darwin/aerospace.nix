# AeroSpace tiling on the Mac, mirroring the niri keymap on the NixOS workstation
# (system/nixos/niri.nix): Hyper (Cmd+Option+Ctrl+Shift) plus one letter. Nothing else uses Hyper, so
# Cmd stays with macOS and Option+hjkl/1-9/Enter with tmux-tilish inside kitty.
{ ... }:
let
  # Hyper: one Kinesis thumb key (left Home). Avoid Hyper+period/comma: macOS uses them.
  m = "cmd-alt-ctrl-shift";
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
          "${m}-t" = "exec-and-forget open -na kitty";
          "${m}-b" = "exec-and-forget open -a 'Google Chrome'";

          # Windows: focus with h/j/k/l, move with the row above (y/u/i/o)
          "${m}-q" = "close";
          "${m}-h" = "focus left";
          "${m}-j" = "focus down";
          "${m}-k" = "focus up";
          "${m}-l" = "focus right";
          "${m}-y" = "move left";
          "${m}-u" = "move down";
          "${m}-i" = "move up";
          "${m}-o" = "move right";
          "${m}-left" = "focus-monitor left";
          "${m}-right" = "focus-monitor right";

          # Workspaces: n/p like tmux, ctrl-arrows like macOS Spaces (AeroSpace replaces Spaces)
          "${m}-n" = "workspace next";
          "${m}-p" = "workspace prev";
          "${m}-rightSquareBracket" = [ "move-node-to-workspace next" "workspace next" ];
          "${m}-leftSquareBracket" = [ "move-node-to-workspace prev" "workspace prev" ];
          "${m}-tab" = "workspace-back-and-forth";
          ctrl-right = "workspace next";
          ctrl-left = "workspace prev";
          ctrl-shift-right = [ "move-node-to-workspace next" "workspace next" ];
          ctrl-shift-left = [ "move-node-to-workspace prev" "workspace prev" ];

          # Sizing and layout (no preset widths in AeroSpace: r flips the split instead)
          "${m}-r" = "layout tiles horizontal vertical";
          "${m}-f" = "fullscreen";
          "${m}-minus" = "resize smart -50";
          "${m}-equal" = "resize smart +50";
          "${m}-w" = "layout accordion tiles";
          "${m}-v" = "layout floating tiling";
        }
        // perWorkspace {
          key = n: "${m}-${n}";
          cmd = n: "workspace ${n}";
        };
    };
  };
}
