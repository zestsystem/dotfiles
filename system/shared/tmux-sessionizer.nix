{ pkgs }:
pkgs.writeShellScriptBin "tmux-sessionizer" ''
  if [[ $# -eq 1 ]]; then
      selected=$1
  else
      roots=("$HOME")
      bases=()
      if [[ -d "$HOME/projects" ]]; then
          bases+=("$HOME/projects")
      fi
      if [[ -d "$HOME/Projects" ]] && ! [[ "$HOME/projects" -ef "$HOME/Projects" ]]; then
          bases+=("$HOME/Projects")
      fi
      for base in "''${bases[@]}"; do
          for dir in "$base" "$base/work" "$base/personal" "$base/fun" "$base/learning"; do
              [[ -d "$dir" ]] && roots+=("$dir")
          done
      done
      selected=$(find "''${roots[@]}" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort -u | fzf)
  fi

  if [[ -z $selected ]]; then
      exit 0
  fi

  selected_name=$(basename "$selected" | tr . _)
  tmux_running=$(pgrep tmux)

  if [[ -z $TMUX ]] && [[ -z $tmux_running ]]; then
      tmux new-session -s "$selected_name" -c "$selected"
      exit 0
  fi

  if ! tmux has-session -t="$selected_name" 2> /dev/null; then
      tmux new-session -ds "$selected_name" -c "$selected"
  fi

  tmux switch-client -t "$selected_name"
''
