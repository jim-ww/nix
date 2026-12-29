{
  pkgs,
  lib,
  ...
}:
let
  wlCopy = lib.getExe' pkgs.wl-clipboard "wl-copy";
in
{
  programs.tmux = {
    enable = true;
    keyMode = "vi";
    escapeTime = 10;
    extraConfig = ''
      set -g mouse on
      set -s set-clipboard on
      set -g copy-command '${wlCopy}'
      bind -T copy-mode-vi y send -X copy-pipe-and-cancel
      set -s extended-keys on
      set -s extended-keys-format csi-u
      set -as terminal-features 'foot*:extkeys'
    '';
  };
}
