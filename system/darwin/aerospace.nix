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
  # Apps that always live on the Voidpet workspace (3): Ando and Discord.
  voidpetApps = {
    Ando = "com.todesktop.251226pzrooli";
    Discord = "com.hnc.Discord";
  };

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

      chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

      ids() { "$aero" list-windows --all --app-bundle-id "$1" --format '%{window-id}' | sort; }

      # Launch with "$@" and move the window it opens (a window id of app $2 not in the list before)
      # onto workspace $1. Moving it by id works wherever AeroSpace first put it.
      place() {
        local ws=$1 app=$2 before id
        shift 2
        before=$(ids "$app")
        nohup "$@" >/dev/null 2>&1 &
        for _ in $(seq 60); do
          id=$(comm -13 <(echo "$before") <(ids "$app") | head -n 1)
          if [ -n "$id" ]; then
            "$aero" move-node-to-workspace --window-id "$id" "$ws"
            return 0
          fi
          sleep 0.25
        done
        echo "workspaces: no new $app window for workspace $ws" >&2
      }

      "$aero" list-windows --all --format '%{window-id}' | while read -r id; do
        "$aero" move-node-to-workspace --window-id "$id" 9 || true
      done

      setup() {
        local ws=$1 name=$2 dir
        dir=$(profile_dir "$3")
        dir=''${dir:-Default}
        # Chrome's own binary hands the window to the running Chrome; `open -na` would start a
        # second Chrome on the same profile folder (and leave "Chrome didn't shut down correctly").
        place "$ws" com.google.Chrome "$chrome" --profile-directory="$dir" --new-window https://claude.ai
        place "$ws" net.kovidgoyal.kitty ${kitty} --title "$name" --directory "$HOME"
        echo "workspace $ws: $name (Chrome profile: $dir)"
      }

      setup 1 personal 'person'
      setup 2 utc 'utc'
      setup 3 voidpet 'void'

      # Voidpet's apps: start each if needed, then move all its windows to 3.
      for app in ${pkgs.lib.concatStringsSep " " (pkgs.lib.mapAttrsToList (name: id: "${name}=${id}") voidpetApps)}; do
        open -a "''${app%%=*}" || continue
        for _ in $(seq 40); do
          [ -n "$(ids "''${app#*=}")" ] && break
          sleep 0.25
        done
        for id in $(ids "''${app#*=}"); do
          "$aero" move-node-to-workspace --window-id "$id" 3
        done
      done
      "$aero" workspace 1
    '';
  };
  workspaces = map toString [ 1 2 3 4 5 6 7 8 9 ];
  perWorkspace =
    f: builtins.listToAttrs (map (n: { name = f.key n; value = f.cmd n; }) workspaces);
in
{
  environment.systemPackages = [ domainWorkspaces ];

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
      # New windows float at their normal size, like plain macOS; Hyper+V tiles one when wanted.
      # Only the first matching rule runs, so the Voidpet rules float too.
      on-window-detected =
        pkgs.lib.mapAttrsToList (_: id: {
          "if".app-id = id;
          run = [
            "layout floating"
            "move-node-to-workspace 3"
          ];
        }) voidpetApps
        ++ [ { run = [ "layout floating" ]; } ];
      mode.main.binding =
        {
          # Apps
          "${m}-t" = "exec-and-forget ${kitty} --directory ~";
          "${m}-b" = "exec-and-forget open -a 'Google Chrome'";
          "${m}-a" = "exec-and-forget open -b com.t3tools.t3code"; # T3 Code (AI)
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
          "${m}-enter" = "fullscreen"; # same key as the PC's true fullscreen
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
