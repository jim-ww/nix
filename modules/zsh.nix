{
  pkgs,
  config,
  ...
}:
{
  programs.zsh = {
    enable = true;
    enableGlobalCompInit = false;
    enableLsColors = false;
    promptInit = "";
  };
  users.users.${config.user}.shell = pkgs.zsh;

  hm = { config, pkgs, ... }: {
    programs.fzf.enableZshIntegration = true; # Ctrl-R, Ctrl-T, Alt-C, **<Tab>
    programs.direnv.enableZshIntegration = false;

    programs.zsh = {
      enable = true;
      dotDir = "${config.xdg.configHome}/zsh";
      autocd = true;

      history = {
        path = "${config.xdg.dataHome}/zsh/zsh_history";
        ignoreDups = true;
      };

      autosuggestion = {
        enable = true;
        strategy = [ ];
      };
      syntaxHighlighting = {
        enable = true;
        highlighters = [
          "main"
          "brackets"
        ];
      };
      historySubstringSearch = {
        enable = true;
        searchUpKey = [
          "^[[A"
          "^[OA"
        ];
        searchDownKey = [
          "^[[B"
          "^[OB"
        ];
      };

      completionInit = ''
        autoload -U compinit && compinit -C
        # compiled copy of the dump; zsh loads the .zwc automatically when it's newer
        [[ $ZDOTDIR/.zcompdump.zwc -nt $ZDOTDIR/.zcompdump ]] || zcompile $ZDOTDIR/.zcompdump
        zstyle ':completion:*' matcher-list ''' 'm:{a-z}={A-Z}' 'l:|=* r:|=*'
        zstyle ':completion:*' menu select
      '';

      initContent = ''
        source ${pkgs.runCommand "direnv.zsh" { } "${pkgs.direnv}/bin/direnv hook zsh > $out"}
        source ${pkgs.runCommand "dircolors.sh" { } "${pkgs.coreutils}/bin/dircolors -b > $out"}

        # match from the start of the line
        HISTORY_SUBSTRING_SEARCH_PREFIXED=1
        HISTORY_SUBSTRING_SEARCH_ENSURE_UNIQUE=1

        # Ctrl-Backspace stops at /
        WORDCHARS=''${WORDCHARS/\/}
        bindkey '^H' backward-kill-word
        bindkey '\e^?' backward-kill-word
        bindkey '^[[3;2~' kill-word
        bindkey '^[[1;5C' forward-word
        bindkey '^[[1;3C' forward-word
        bindkey '^[[1;5D' backward-word
        bindkey '^[[1;3D' backward-word

        ${builtins.readFile ./zsh-autosuggest.zsh}
        ZSH_AUTOSUGGEST_STRATEGY=(history_existing)

        PROMPT='%B%(?.%F{green}.%F{red})ジ%f%b %B%F{cyan}%1~%f%b '
      '';
    };
  };
}
