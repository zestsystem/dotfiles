# Keeps the login keyring open without anyone typing: at start-up (also before the first login) and after a restart.
# The keyring has its own random password, sealed to this computer's security chip, so the login password isn't stored.
# Set up once per machine with keyring-unlock-setup; until then the service does nothing.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  user = config.zestsystem.username;
  python = pkgs.python3.withPackages (p: [ p.pygobject3 ]);
  # Holds the sealed password, a recovery copy and the keyring as it was before the change.
  folder = "keyring-unlock";
  unlock = pkgs.writeShellApplication {
    name = "keyring-unlock";
    text = ''
      export GI_TYPELIB_PATH=${lib.makeSearchPath "lib/girepository-1.0" [ pkgs.glib.out ]}
      exec ${lib.getExe python} ${./keyring-unlock.py} "$@"
    '';
  };
  setup = pkgs.writeShellApplication {
    name = "keyring-unlock-setup";
    runtimeInputs = [
      pkgs.age
      pkgs.coreutils
      pkgs.systemd
      unlock
    ];
    text = builtins.readFile ./keyring-unlock-setup.sh;
  };
in
{
  home-manager.users.${user} = {
    home.packages = [ setup ];
    systemd.user.services.keyring-unlock = {
      Unit = {
        Description = "Keeps the login keyring open";
        ConditionPathExists = "%h/.local/share/${folder}/password.cred";
      };
      Service = {
        LoadCredentialEncrypted = "password:%h/.local/share/${folder}/password.cred";
        ExecStart = "${lib.getExe unlock} watch";
        Restart = "always";
        RestartSec = 2;
      };
      Install.WantedBy = [ "default.target" ];
    };
  };
}
