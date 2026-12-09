{ inputs }:
{ pkgs, ... }:
let
  shared-config = import ../shared/home-manager.nix { inherit inputs; };
  channelNode = pkgs.nodejs_22;
  # Security floor: use the channel's Node once it reaches 22.23.4, else the pinned patched build.
  nodejs =
    if pkgs.lib.versionAtLeast channelNode.version "22.23.4" then
      channelNode
    else
      inputs.nixpkgs-node.legacyPackages.${pkgs.stdenv.hostPlatform.system}.nodejs_22;
  shared-packages = import ../shared/home-manager-packages.nix { inherit pkgs nodejs; };
in
{
  imports = [ shared-config ];

  home.packages = shared-packages;

  # Map Caps Lock -> Hyper (Cmd+Option+Ctrl+Shift) when held, Escape when tapped,
  # so AeroSpace Hyper bindings work on the built-in Mac keyboard without the Kinesis.
  # Merges idempotently into ~/.config/karabiner/karabiner.json (preserving existing rules).
  home.activation.karabinerCapsHyper = pkgs.lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    ${pkgs.python3}/bin/python3 - <<'PY'
import json, os
from pathlib import Path

cfg_path = Path.home() / ".config" / "karabiner" / "karabiner.json"
rule_desc = "Caps Lock -> Hyper (Cmd+Option+Ctrl+Shift) on hold, Escape on tap"
rule = {
    "description": rule_desc,
    "manipulators": [
        {
            "type": "basic",
            "from": {
                "key_code": "caps_lock",
                "modifiers": {"optional": ["any"]},
            },
            "to": [
                {
                    "key_code": "left_shift",
                    "modifiers": ["left_command", "left_control", "left_option"],
                }
            ],
            "to_if_alone": [{"key_code": "escape"}],
        }
    ],
}

cfg_path.parent.mkdir(parents=True, exist_ok=True)
if cfg_path.exists():
    data = json.loads(cfg_path.read_text())
else:
    data = {
        "profiles": [
            {
                "name": "Default profile",
                "selected": True,
                "complex_modifications": {"rules": []},
            }
        ]
    }

profiles = data.setdefault("profiles", [])
if not profiles:
    profiles.append({"name": "Default profile", "selected": True, "complex_modifications": {"rules": []}})

target = next((p for p in profiles if p.get("selected")), profiles[0])
rules = target.setdefault("complex_modifications", {}).setdefault("rules", [])
rules[:] = [r for r in rules if r.get("description") != rule_desc]
rules.insert(0, rule)

tmp = cfg_path.with_suffix(".json.tmp")
tmp.write_text(json.dumps(data, indent=2) + "\n")
os.replace(tmp, cfg_path)
PY
  '';

  # mac-app-util's SBCL runtime fails to start on this Mac ("failed to allocate 1048576 bytes at
  # 0x300100000"), which fails the Home Manager activation too; skip its trampolines here as well.
  targets.darwin.mac-app-util.enable = false;
}
