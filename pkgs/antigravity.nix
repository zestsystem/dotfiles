# Antigravity IDE (x86_64-linux) at the release in antigravity.json, which the daily
# app-updates workflow refreshes from Google's update server, ahead of nixpkgs.
{ pkgs }:
let
  info = pkgs.lib.importJSON ./antigravity.json;
in
pkgs.antigravity-ide.overrideAttrs {
  inherit (info) version;
  src = pkgs.fetchurl { inherit (info) url sha256; };
}
