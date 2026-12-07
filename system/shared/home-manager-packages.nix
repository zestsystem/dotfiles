{
  pkgs,
  # Callers may pass a patched Node; defaults to the channel's.
  nodejs ? pkgs.nodejs_22,
  ...
}:
with pkgs;
[
  doppler
  fastfetch # system summary for screenshots (neofetch successor)
  fd
  ffmpeg
  fzf
  gh
  jq
  just
  nurl
  ripgrep
  nodejs
  mysql84
  bun
  yt-dlp
]
