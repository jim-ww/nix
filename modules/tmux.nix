{
  programs.tmux = {
    enable = true;
    keyMode = "vi";
    extraConfig = ''
      set -g mouse on
      set -s extended-keys on
      set -s extended-keys-format csi-u
      set -as terminal-features 'foot*:extkeys'
    '';
  };
}
