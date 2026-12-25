# Claude Code portable config: link CLAUDE.md, settings, and skills from this
# repo into ~/.claude as writable out-of-store symlinks, so edits made by
# Claude sessions land in the repo working tree (and get committed + pushed).
# delegation-scorecard.md is intentionally NOT synced: this repo is public and
# the scorecard accumulates work internals — it stays machine-local in ~/.claude.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  settings = builtins.fromJSON (builtins.readFile ../../claude-code/settings.json);
  linuxSettings = settings // {
    # afplay is macOS-only; auto-sync assumes ~/.config itself is the Git root.
    # Keep the PreToolUse secret-read guard and all other portable settings.
    hooks = builtins.removeAttrs settings.hooks [
      "Notification"
      "Stop"
    ];
  };
  src = "${config.home.homeDirectory}/.config/claude-code";
  # macOS: ~/.config is this repo's working tree, so link out-of-store and edits land in Git.
  # Linux: no working tree at ~/.config, so link the copies from the flake source instead.
  link = path: {
    source =
      if pkgs.stdenv.isDarwin then
        config.lib.file.mkOutOfStoreSymlink "${src}/${path}"
      else
        ../../claude-code + "/${path}";
    # replace the hand-made symlinks from the initial setup on first switch
    force = true;
  };
  # Subscriptions beside the default ~/.claude (personal), matching the Mac's ~/.claude-<slot> dirs.
  # The Mac keeps its own machine-local claude-<slot> wrappers, so the commands below are Linux-only.
  accounts = [
    "utc"
    "mk"
    "voidpet"
  ];
  configDirs = [ ".claude" ] ++ lib.optionals pkgs.stdenv.isLinux (map (a: ".claude-${a}") accounts);
  sharedFiles =
    dir:
    {
      "${dir}/CLAUDE.md" = link "CLAUDE.md";
      "${dir}/settings.json" =
        if pkgs.stdenv.isDarwin then
          link "settings.json"
        else
          {
            text = builtins.toJSON linuxSettings;
            force = true;
          };
      "${dir}/skills/design-duel" = link "skills/design-duel";
      "${dir}/skills/frontend-design" = link "skills/frontend-design";
      "${dir}/skills/nano-banana" = link "skills/nano-banana";
    };
  # `claude-utc`, `claude-voidpet`: Claude Code on that subscription (plain `claude` = personal).
  accountCommand =
    a:
    pkgs.writeShellScriptBin "claude-${a}" ''
      export CLAUDE_CONFIG_DIR="$HOME/.claude-${a}"
      exec claude "$@"
    '';
  webAccounts = [ "personal" ] ++ accounts;
  # Linux has no Claude desktop app: claude.ai in its own Firefox profile per account
  # (app menu "Claude (personal|utc|voidpet)"), each staying signed in to its own subscription.
  webCommand =
    a:
    pkgs.writeShellScriptBin "claude-web-${a}" ''
      profile="$HOME/.local/share/claude-web/${a}"
      mkdir -p "$profile"
      exec firefox --new-instance --profile "$profile" --name "claude-${a}" https://claude.ai "$@"
    '';
in
{
  home.file = lib.mkMerge (
    map sharedFiles configDirs
    ++ lib.optional pkgs.stdenv.isLinux {
      # settings.json hooks and PATH expect ~/.config/claude-code/bin (the repo checkout on macOS).
      ".config/claude-code/bin".source = ../../claude-code/bin;
      # CLAUDE.md imports ~/.config/agents/PROTOCOL.md.
      ".config/agents".source = ../../agents;
    }
  );
  # Claude Code from Anthropic's native installer (~/.local/bin/claude, auto-updates itself), as on
  # the Mac: nixpkgs' claude-code trails releases and newly launched models. Needs nix-ld on NixOS.
  home.activation.claudeCodeNative = lib.mkIf pkgs.stdenv.isLinux (
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      if [ ! -e "$HOME/.local/bin/claude" ]; then
        export PATH="${
          lib.makeBinPath [
            pkgs.bash
            pkgs.curl
            pkgs.coreutils
            pkgs.gnugrep
            pkgs.gnused
            pkgs.gawk
            pkgs.jq
          ]
        }:$PATH"
        run bash -c 'curl -fsSL https://claude.ai/install.sh | bash' \
          || echo "claude-code: native install failed; run: curl -fsSL https://claude.ai/install.sh | bash" >&2
      fi
    ''
  );
  # Mirror machine-local skills (e.g. ~/.claude/skills/emil-* and ~/.claude/emilkowalski-skills)
  # across every account/agent skill directory without storing private/course skills in this repo.
  home.activation.syncLocalSkills = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ -x "${../../claude-code/bin/sync-local-skills}" ]; then
      SYNC_LOCAL_SKILLS_QUIET=1 ${pkgs.bash}/bin/bash "${../../claude-code/bin/sync-local-skills}" || true
    fi
  '';
  home.packages = lib.optionals pkgs.stdenv.isLinux (
    map accountCommand accounts ++ map webCommand webAccounts
  );
  xdg.desktopEntries = lib.mkIf pkgs.stdenv.isLinux (
    lib.listToAttrs (
      map (a: {
        name = "claude-${a}";
        value = {
          name = "Claude (${a})";
          exec = "claude-web-${a}";
          icon = "web-browser";
          categories = [ "Network" ];
          settings.StartupWMClass = "claude-${a}";
        };
      }) webAccounts
    )
  );

  # Weekly delegation economics/quality digest (Mondays 9:23am local) —
  # writes to ~/.claude/delegation-reports/. Declared here so it activates
  # on any machine after darwin-rebuild switch.
  launchd = lib.mkIf pkgs.stdenv.isDarwin {
    agents.delegation-report = {
      enable = true;
      config = {
        ProgramArguments = [ "${src}/bin/delegation-report.sh" ];
        StartCalendarInterval = [
          {
            Weekday = 1;
            Hour = 9;
            Minute = 23;
          }
        ];
        StandardOutPath = "${config.home.homeDirectory}/.claude/delegation-reports/launchd.log";
        StandardErrorPath = "${config.home.homeDirectory}/.claude/delegation-reports/launchd.err.log";
      };
    };
    # Daily host-wide worktree sweep (04:47 local) over every repo under ~/projects:
    # removes only trees already merged to origin/main, idle >7d, no live process,
    # after archiving tracked+untracked state. Unmerged trees are reported, never removed.
    # Log: ~/.claude/logs/worktree-sweep/<date>.log
    agents.worktree-sweep = {
      enable = true;
      config = {
        ProgramArguments = [ "${src}/bin/worktree-sweep-all" ];
        StartCalendarInterval = [
          {
            Hour = 4;
            Minute = 47;
          }
        ];
        LowPriorityIO = true;
        Nice = 10;
        StandardOutPath = "${config.home.homeDirectory}/.claude/logs/worktree-sweep/launchd.log";
        StandardErrorPath = "${config.home.homeDirectory}/.claude/logs/worktree-sweep/launchd.err.log";
      };
    };
  };
}
