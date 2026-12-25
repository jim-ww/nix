{ pkgs, ... }:
with pkgs;
[
  # cli
  fd
  fzf
  jq
  lf
  gdu
  tree
  file
  lsof
  tealdeer
  bluetuith
  fastfetch-unwrapped
  nixfmt
  nh
  btop
  tmux
  ripgrep
  _7zz-rar
  udiskie
  android-tools

  imv
  mpv
  ffmpeg
  yt-dlp # or spotdl
  rmpc
  ani-cli
  alda

  gitMinimal
  git-remote-gcrypt
  git-filter-repo
  gh
  transmission_4
  wormhole-william # or croc
  nix-search-cli
  restic

  age
  sops
  openssl
  gocryptfs
  monero-cli

  (pkgs.writeShellScriptBin "ms2pdf" ''${lib.getExe' pkgs.groff "groff"} -mms -Kutf8 -Tps "$1" | ${pkgs.ghostscript}/bin/ps2pdf - "$2"'') # usage: ms2pdf <input.ms> <output.pdf>

  distrobox
  claude-code

  # dev
  go_1_27
  gcc
  gnumake
  (removeAttrs python3Minimal [ "doc" ]) # its doc (sphinx) fails to build
  nodejs-slim
  pnpm
  curlie
  sqlite

  air
  sqlc
  tailwindcss_4
  goose
  goreleaser

  godot
  tailcat
  fluidsynth
  csound
  bisq2
  tgpt
  proton-cli
  gh-dash
  opentofu
]
