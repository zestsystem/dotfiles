{ inputs }:
{ pkgs, lib, config, ... }:
let
  catppuccin-bat = pkgs.fetchFromGitHub {
    owner = "catppuccin";
    repo = "bat";
    rev = "ba4d16880d63e656acced2b7d4e034e4a93f74b1";
    sha256 = "sha256-6WVKQErGdaqb++oaXnY3i6/GuH2FhTgK0v4TN4Y0Wbw=";
  };
  system = pkgs.stdenv.hostPlatform.system;
  isDarwin = system == "aarch64-darwin" || system == "x86_64-darwin";
  vim-just = pkgs.vimUtils.buildVimPlugin {
    name = "vim-just";
    nativeBuildInputs = with pkgs; [
      pkg-config
      readline
    ];
    src = pkgs.fetchFromGitHub {
      owner = "NoahTheDuke";
      repo = "vim-just";
      rev = "927b41825b9cd07a40fc15b4c68635c4b36fa923";
      sha256 = "sha256-BmxYWUVBzTowH68eWNrQKV1fNN9d1hRuCnXqbEagRoY=";
    };
  };
  zsh-z = pkgs.fetchFromGitHub {
    owner = "agkozak";
    repo = "zsh-z";
    rev = "da8dee3ccaf882d1bf653c34850041025616ceb5";
    sha256 = "sha256-MHb9Q7mwgWAs99vom6a2aODB40I9JTBaJnbvTYbMwiA=";
  };
in
{
  imports = [ ./claude-code.nix ];

  #---------------------------------------------------------------------
  # home
  #---------------------------------------------------------------------

  home.sessionVariables = {
    CHARM_HOST = "localhost";
    EDITOR = "nvim";
    LANG = "en_US.UTF-8";
    LC_ALL = "en_US.UTF-8";
    LC_CTYPE = "en_US.UTF-8";
    PULUMI_K8S_SUPPRESS_HELM_HOOK_WARNINGS = "true";
    PULUMI_SKIP_UPDATE_CHECK = "true";
    UTC_REVIEW_FAMILY_A = "gemini";
  };

  # On PATH for every zsh, not just interactive ones: .zshenv loads these, so `ssh host cmd`, T3 Code's
  # environments and GUI apps that read the login shell's environment all find claude and the helpers.
  home.sessionPath = [
    "$HOME/.local/bin"
    "$HOME/.config/claude-code/bin"
    "${config.home.homeDirectory}/Development/language/go/bin"
  ];

  home.stateVersion = "23.11";

  #---------------------------------------------------------------------
  # programs
  #---------------------------------------------------------------------

  programs.bat = {
    enable = true;
    config = {
      theme = "catppuccin";
    };
    themes = {
      catppuccin = {
        src = pkgs.fetchFromGitHub {
          owner = "catppuccin";
          repo = "bat";
          rev = "ba4d16880d63e656acced2b7d4e034e4a93f74b1";
          sha256 = "sha256-6WVKQErGdaqb++oaXnY3i6/GuH2FhTgK0v4TN4Y0Wbw=";
        };
      };
    };
  };

  programs.bottom.enable = true;

  programs.direnv = {
    enable = true;
    enableZshIntegration = true;
    nix-direnv.enable = true;
  };

  programs.go = {
    enable = true;
    # Go's env file doesn't expand $HOME, so give it the real path.
    env.GOPATH = "${config.home.homeDirectory}/Development/language/go";
  };

  programs.delta = {
    enable = true;
    enableGitIntegration = true;
    options = {
      chameleon = {
        dark = true;
        line-numbers = true;
        side-by-side = true;
        keep-plus-minus-markers = true;
        syntax-theme = "Nord";
        file-style = "#434C5E bold";
        file-decoration-style = "#434C5E ul";
        file-added-label = "[+]";
        file-copied-label = "[==]";
        file-modified-label = "[*]";
        file-removed-label = "[-]";
        file-renamed-label = "[->]";
        hunk-header-style = "omit";
        line-numbers-left-format = " {nm:>1} │";
        line-numbers-left-style = "red";
        line-numbers-right-format = " {np:>1} │";
        line-numbers-right-style = "green";
        line-numbers-minus-style = "red italic black";
        line-numbers-plus-style = "green italic black";
        line-numbers-zero-style = "#434C5E italic";
        minus-style = "bold red";
        minus-emph-style = "bold red";
        plus-style = "bold green";
        plus-emph-style = "bold green";
        zero-style = "syntax";
        blame-code-style = "syntax";
        blame-format = "{author:<18} ({commit:>7}) {timestamp:^12} ";
        blame-palette = "#2E3440 #3B4252 #434C5E #4C566A";
      };
      features = "chameleon";
      side-by-side = true;
    };
  };

  programs.git = {
    enable = true;
    settings = {
      user.email = "mk337337@gmail.com";
      user.name = "zestsystem";
      color.ui = true;
      diff.colorMoved = "zebra";
      fetch.prune = true;
      github.user = "zestsystem";
      init.defaultBranch = "main";
      merge.conflictstyle = "diff3";
      push.autoSetupRemote = true;
      rebase.autoStash = true;
      # gh's login doubles as git's GitHub HTTPS credentials (what `gh auth setup-git` would
      # write, but this config is read-only). The empty entry clears any system helper first.
      credential."https://github.com".helper = [
        ""
        "!${pkgs.gh}/bin/gh auth git-credential"
      ];
      credential."https://gist.github.com".helper = [
        ""
        "!${pkgs.gh}/bin/gh auth git-credential"
      ];
    };
  };

  programs.kitty = {
    enable = true;
    shellIntegration.mode = "enabled";
    settings = {
      shell = "${pkgs.zsh}/bin/zsh";
      foreground = "#CAD3F5";
      background = "#0F0015";
      selection_foreground = "#24273A";
      selection_background = "#F4DBD6";
      cursor = "#F4DBD6";
      cursor_text_color = "#24273A";
      url_color = "#F4DBD6";
      active_border_color = "#B7BDF8";
      inactive_border_color = "#6E738D";
      bell_border_color = "#EED49F";
      wayland_titlebar_color = "system";
      macos_titlebar_color = "system";
      active_tab_foreground = "#181926";
      active_tab_background = "#C6A0F6";
      inactive_tab_foreground = "#CAD3F5";
      inactive_tab_background = "#1E2030";
      tab_bar_background = "#181926";
      mark1_foreground = "#24273A";
      mark1_background = "#B7BDF8";
      mark2_foreground = "#24273A";
      mark2_background = "#C6A0F6";
      mark3_foreground = "#24273A";
      mark3_background = "#7DC4E4";
      color0 = "#494D64";
      color8 = "#5B6078";
      color1 = "#ED8796";
      color9 = "#ED8796";
      color2 = "#A6DA95";
      color10 = "#A6DA95";
      color3 = "#EED49F";
      color11 = "#EED49F";
      color4 = "#8AADF4";
      color12 = "#8AADF4";
      color5 = "#F5BDE6";
      color13 = "#F5BDE6";
      color6 = "#8BD5CA";
      color14 = "#8BD5CA";
      color7 = "#B8C0E0";
      color15 = "#A5ADCB";
      background_opacity = "0.9";
      font_size = "15";
      allow_remote_control = "yes";
      listen_on = "unix:/tmp/kitty";
      enabled_layouts = "splits";
    };
    themeFile = "Catppuccin-Macchiato";
  };

  programs.neovim = (inputs.zestsystem-nvim.lib.mkHomeManager { inherit system; }) // {
    extraConfig = ''
      lua << EOF
        vim.g.rainbow_delimiters = {
          strategy = {
            [""] = require 'rainbow-delimiters.strategy.no-op',
          },
        }

        require 'zestsystem'.init()
      EOF
    '';
  };

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    settings = {
      "*" = {
        AddKeysToAgent = "yes";
        ServerAliveInterval = 60;
        ServerAliveCountMax = 3;
      };
      "github.com" = {
        HostName = "github.com";
        User = "git";
        IdentityFile = "~/.ssh/id_ed25519";
      };
    };
  };

  programs.tmux = {
    enable = true;
    extraConfig = ''
      set-option -a terminal-overrides ",*256col*:RGB"

      # Override tmux-sensible's default-command to use zsh
      set-option -g default-command "${pkgs.zsh}/bin/zsh"

      bind-key -r f run-shell "tmux neww tmux-sessionizer"

      # Change prefix from 'Ctrl+B' to 'Ctrl+A'
      unbind C-b
      set-option -g prefix C-a
      bind-key C-a send-prefix
    '';
    plugins = with pkgs; [
      customTmux.catppuccin
      tmuxPlugins.sensible
      tmuxPlugins.resurrect
      tmuxPlugins.continuum
      tmuxPlugins.sessionist
      tmuxPlugins.yank
      tmuxPlugins.tmux-fzf
      tmuxPlugins.tilish
    ];
    shell = "${pkgs.zsh}/bin/zsh";
    terminal = if isDarwin then "screen-256color" else "xterm-256color";
  };

  programs.zsh = {
    enable = true;
    autosuggestion.enable = true;
    enableCompletion = true;
    syntaxHighlighting.enable = true;

    oh-my-zsh = {
      enable = true;
      plugins = [ "git" ];
      theme = "robbyrussell";
    };

    shellAliases = {
      cat = "bat";
      wt = "git worktree";

      # Use 'bunx' to run commands from the bun package manager
      # Pinned (2026-10-23): bare `bunx opencode-ai` pulled the newest npm release on every run. Bump
      # deliberately to a release at least ~3 days old.
      opencode = "bunx opencode-ai@1.19.1";
    }
    // lib.optionalAttrs isDarwin {
      # ChatGPT.app moved the CLI into codex-cli/bin (2026-10); the old Resources/codex path no longer exists.
      codex = "/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex";
    };

    plugins = [
      {
        name = "zsh-z";
        src = zsh-z;
      }
    ];

    initContent = ''
      # Only for a real terminal: apps that read the shell's environment (zsh -il with no terminal) and
      # editor panes shouldn't get dropped into tmux.
      if [ -z "$TMUX" ] && [ -t 0 ] && [ -t 1 ] && [ "$TERM_PROGRAM" != "vscode" ]; then tmux a || tmux new; fi

      bindkey -s '^f' 'tmux neww tmux-sessionizer^M'


      # Load secrets from ~/.env (populated by 'just secrets')
      if [ -e ~/.env ]; then
        . ~/.env
        unset SSH_PRIVATE_KEY
      fi
    '';
  };
}
