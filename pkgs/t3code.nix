# T3 Code ahead of nixpkgs (which still ships 0.1.8): nixpkgs' own recipe, newer release.
# To bump: set version, the source hash (`nix hash path` of the tag's tree, or let a build print it),
# and set pnpmHash and cargoHash to lib.fakeHash; scripts/update-apps.sh fills both in.
{ pkgs }:
let
  version = "0.1.14";
  srcHash = "sha256-sR8dtnMN4GgSDIxpHf184n5LmclPPLGXsw+twSI/IlE=";
  pnpmHash = "sha256-OOWOuXgI5fEcdAF+SjJnJW5waKB9vMxHHYk1JtesL1o=";
  # The resource-monitor sidecar's Rust crates (same source tree, own fingerprint).
  cargoHash = "sha256-QartZALjE2BxgfKcV3CJjtG6oSNE/Vcbz2ESx1UrRbk=";

  unwrapped = pkgs.t3code.unwrapped.overrideAttrs (
    final: prev: {
      inherit version;
      src = pkgs.fetchFromGitHub {
        owner = "pingdotgg";
        repo = "t3code";
        tag = "v${version}";
        hash = srcHash;
      };
      pnpmDeps = pkgs.fetchPnpmDeps {
        pnpm = pkgs.pnpm_12;
        inherit (final)
          pname
          version
          src
          pnpmWorkspaces
          ;
        fetcherVersion = 5;
        hash = pnpmHash;
      };
      # nixpkgs' recipe rewrites the dev server's "localhost" default to "127.0.0.1" with
      # --replace-fail; upstream 0.1.14 already defaults to 127.0.0.1 and reworded the line,
      # so the substitution fails the build. Make it tolerant, then assert the default holds.
      postPatch =
        builtins.replaceStrings [ "--replace-fail" ] [ "--replace-quiet" ] (prev.postPatch or "")
        + ''
          grep -qF '"127.0.0.1"' apps/web/vite.config.ts \
            || { echo "t3code: vite dev host no longer defaults to 127.0.0.1" >&2; exit 1; }
        '';
      # Voice input: koffi's prebuilt addon (it loads the speech engine) needs libstdc++, which
      # nixpkgs' recipe only adds for node-pty. No match fails the build, so a bump can't
      # silently break voice again.
      postFixup = (prev.postFixup or "") + ''
        for module in "$out"/libexec/t3code/node_modules/.pnpm/@koromix+koffi-linux-x64@*/node_modules/@koromix/koffi-linux-x64/linux_x64/koffi.node; do
          patchelf --add-rpath ${pkgs.lib.getLib pkgs.stdenv.cc.cc}/lib "$module"
        done
      '';
    }
  );
  resourceMonitor = pkgs.rustPlatform.buildRustPackage {
    pname = "t3code-resource-monitor";
    inherit version cargoHash;
    inherit (unwrapped) src;
    sourceRoot = "${unwrapped.src.name}/native/resource-monitor";
    meta.mainProgram = "t3-resource-monitor";
  };
  t3code = pkgs.t3code.override {
    t3code-unwrapped = unwrapped;
    t3code-resource-monitor = resourceMonitor;
  };

  # A T3 Code app on another machine that uses this host as an SSH environment starts a
  # detached `t3 serve --base-dir ~/.t3` (hardcoded) when the local app is not running. It
  # outlives the SSH session and holds ~/.t3's ownership lock, so the local app then refuses
  # to start ("This T3 home is unavailable"). Before launching, stop that server, but only
  # one the SSH launcher recorded as its own managed server. The remote app then reconnects
  # and adopts the local app's server, since its launcher adopts a running default server.
  reclaimHome = pkgs.writeShellApplication {
    name = "t3code-desktop";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.gnused
      pkgs.libnotify
    ];
    text = ''
      home="''${T3CODE_HOME:-$HOME/.t3}"
      pid="$(sed -n 's/.*"pid":\([0-9]*\).*/\1/p' "$home/userdata/server-runtime.json" 2>/dev/null || true)"
      ssh_managed=0
      if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
        for dir in "$home"/ssh-launch/*/; do
          if [ "$(cat "$dir/pid" 2>/dev/null)" = "$pid" ] \
            && [ "$(cat "$dir/managed" 2>/dev/null)" = "managed" ] \
            && tr '\0' ' ' <"/proc/$pid/cmdline" | grep -q -- " serve .*--base-dir $home"; then
            ssh_managed=1
          fi
        done
      fi
      if [ "$ssh_managed" = 1 ]; then
        if [ -n "''${T3CODE_RECLAIM_DRY_RUN:-}" ]; then
          echo "would stop SSH-launched T3 server $pid"
          exit 0
        fi
        notify-send -a "T3 Code" "T3 Code" "Stopping the SSH-launched T3 server (PID $pid) so this app can use $home." || true
        kill -TERM "$pid" 2>/dev/null || true
        for _ in $(seq 50); do
          kill -0 "$pid" 2>/dev/null || break
          sleep 0.2
        done
        kill -KILL "$pid" 2>/dev/null || true
      elif [ -n "''${T3CODE_RECLAIM_DRY_RUN:-}" ]; then
        echo "nothing to stop"
        exit 0
      fi
      # The app registers itself for t3code:// links. Unpackaged Electron would register the bare
      # electron binary, which then opens without an app; point the link at this launcher instead.
      T3CODE_DESKTOP_LAUNCHER_PATH="$(realpath -s "$0")"
      export T3CODE_DESKTOP_LAUNCHER_PATH
      exec ${t3code}/bin/t3code-desktop "$@"
    '';
  };
in
pkgs.symlinkJoin {
  name = "t3code-${version}";
  paths = [ t3code ];
  postBuild = ''
    rm $out/bin/t3code-desktop
    ln -s ${reclaimHome}/bin/t3code-desktop $out/bin/t3code-desktop
  '';
  inherit (t3code) meta;
}
