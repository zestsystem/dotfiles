# AeroSpace tiling on the Mac, mirroring the niri keymap on the NixOS workstation
# (system/nixos/niri.nix): Hyper (Cmd+Option+Ctrl+Shift) plus one letter. Nothing else uses Hyper, so
# Cmd stays with macOS and Option+hjkl/1-9/Enter with tmux-tilish inside kitty.
{ pkgs, ... }:
let
  # Hyper: one Kinesis thumb key (left Home). Avoid Hyper+period/comma: macOS uses them.
  m = "cmd-alt-ctrl-shift";
  # kitty's own binary (the same package as programs.kitty, via useGlobalPkgs): `open -a kitty`
  # can resolve to a stale mac-app-util trampoline applet ("Press Run to run this script").
  kitty = "${pkgs.kitty}/bin/kitty";

  # `workspaces` (or Hyper+D): one workspace per domain, 1 personal, 2 UTC, 3 Voidpet, each with a
  # Chrome window in that domain's Chrome profile (claude.ai open, signed in to that subscription)
  # and its own kitty. Everything already open is parked on workspace 9 first, so a crowded
  # workspace (AeroSpace adopts every open window at startup) is cleaned up in one go.
  # Chrome profiles are found by their display name: one containing "utc", one containing "void";
  # personal is one containing "person", otherwise the Default profile.
  domainWorkspaces = pkgs.writeShellApplication {
    name = "workspaces";
    runtimeInputs = [ pkgs.jq ];
    text = ''
      aero=/run/current-system/sw/bin/aerospace
      state="$HOME/Library/Application Support/Google/Chrome/Local State"

      profile_dir() {
        [ -f "$state" ] || return 0
        jq -r --arg p "$1" \
          '.profile.info_cache | to_entries[] | select(.value.name | test($p; "i")) | .key' \
          "$state" | head -n 1
      }

      count() { "$aero" list-windows --workspace "$1" --count; }

      # Wait (up to 10s) until workspace $1 holds more than $2 windows.
      wait_for_window() {
        for _ in $(seq 40); do
          [ "$(count "$1")" -gt "$2" ] && return 0
          sleep 0.25
        done
        echo "workspaces: no new window appeared on workspace $1" >&2
      }

      "$aero" list-windows --all --format '%{window-id}' | while read -r id; do
        "$aero" move-node-to-workspace --window-id "$id" 9 || true
      done

      setup() {
        local ws=$1 name=$2 dir
        dir=$(profile_dir "$3")
        dir=''${dir:-Default}
        "$aero" workspace "$ws"
        n=$(count "$ws")
        open -na "Google Chrome" --args --profile-directory="$dir" --new-window https://claude.ai
        wait_for_window "$ws" "$n"
        n=$(count "$ws")
        nohup ${kitty} --title "$name" --directory "$HOME" >/dev/null 2>&1 &
        wait_for_window "$ws" "$n"
        echo "workspace $ws: $name (Chrome profile: $dir)"
      }

      setup 1 personal 'person'
      setup 2 utc 'utc'
      setup 3 voidpet 'void'
      "$aero" workspace 1
    '';
  };
  workspaces = map toString [ 1 2 3 4 5 6 7 8 9 ];
  perWorkspace =
    f: builtins.listToAttrs (map (n: { name = f.key n; value = f.cmd n; }) workspaces);
in
{
  # Off: the user went back to plain macOS windows and desktops (2026-12). Flip to true to retry;
  # it works best with a single macOS desktop and Full Disk Access for the workspaces script.
  environment.systemPackages = [ ];

  services.aerospace = {
    enable = false;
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
          "${m}-t" = "exec-and-forget ${kitty} --directory ~";
          "${m}-b" = "exec-and-forget open -a 'Google Chrome'";
          "${m}-d" = "exec-and-forget ${domainWorkspaces}/bin/workspaces";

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
