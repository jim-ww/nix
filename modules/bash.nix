{ pkgs, ... }:
{
  programs.nix-index.enableBashIntegration = false;
  programs.bash.enableLsColors = false;
  programs.bash.interactiveShellInit = ''
    source ${pkgs.runCommand "dircolors.bash" { } "${pkgs.coreutils}/bin/dircolors -b > $out"}
  '';

  hm = { config, ... }: {
    systemd.user.tmpfiles.rules = [ "d ${config.xdg.dataHome}/bash 0700" ];

    programs.bash = {
      enable = true;

      initExtra = ''
        HISTFILE="${config.xdg.dataHome}/bash/bash_history"
        HISTCONTROL=ignoredups
        . "$HOME/.profile"

        shopt -s autocd

        __custom_prompt() {
          local last_status=$?
          local color
          if [[ $last_status -eq 0 ]]; then
            color='\[\e[1;32m\]'
          else
            color='\[\e[1;31m\]'
          fi
          PS1="''${color}ジ\[\e[0m\] \[\e[1;36m\]\W\[\e[0m\] "
        }
        PROMPT_COMMAND="__custom_prompt''${PROMPT_COMMAND:+; $PROMPT_COMMAND}"

        bind 'set completion-ignore-case on'
      '';
    };
  };
}
