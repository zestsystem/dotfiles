# Voxtype: local voice dictation, typed at the cursor of the focused window.
# Hyper+D starts and stops, Hyper+X cancels (niri.nix; niri binds have no key release, so no hold-to-talk).
# Compositor binds only: the built-in hotkey needs the `input` group, which exposes every keystroke.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  user = config.zestsystem.username;
  package = pkgs.voxtype-onnx;
  model = "parakeet-tdt-0.6b-v3-int8"; # ~640 MB, fast on CPU; kept in ~/.local/share/voxtype/models
  configFile = (pkgs.formats.toml { }).generate "voxtype-config.toml" {
    engine = "parakeet";
    state_file = "auto";
    hotkey.enabled = false;
    audio = {
      device = "default";
      sample_rate = 16000;
      max_duration_secs = 300;
      feedback = {
        enabled = true;
        theme = "subtle";
        volume = 0.5;
      };
    };
    parakeet = {
      inherit model;
      model_type = "tdt";
    };
    osd.enabled = false; # its frontends aren't in the Nix package; Waybar shows the state instead
    output = {
      mode = "type";
      fallback_to_clipboard = true;
      # Time to let go of Hyper, so the typed text isn't read as shortcuts.
      pre_type_delay_ms = 150;
      notification = {
        on_recording_start = false;
        on_recording_stop = false;
        on_transcription = false;
        on_no_speech = true;
      };
    };
  };
in
{
  home-manager.users.${user} = {
    home.packages = [ package ];
    xdg.configFile."voxtype/config.toml".source = configFile;

    systemd.user.services.voxtype = {
      Unit = {
        Description = "Voxtype voice dictation";
        PartOf = [ "graphical-session.target" ];
        After = [
          "graphical-session.target"
          "pipewire.service"
          "pipewire-pulse.service"
        ];
        X-Restart-Triggers = [ "${configFile}" ];
      };
      Service = {
        # Fetches the model on a new machine; does nothing once it's there.
        ExecStartPre = "${pkgs.runtimeShell} -c 'test -d %h/.local/share/voxtype/models/${model} || ${lib.getExe' package "voxtype"} setup --download --model ${model} --quiet --no-post-install'";
        ExecStart = "${lib.getExe' package "voxtype"} daemon";
        TimeoutStartSec = 900;
        Restart = "on-failure";
        RestartSec = 5;
        # When its sound output breaks it logs hundreds of lines a second, which pushes everything else out of the journal.
        LogRateLimitIntervalSec = 60;
        LogRateLimitBurst = 100;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
