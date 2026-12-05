{ config, ... }:
{
  services.kpass = {
    enable = true;
    secretService = true;
    database = "/home/${config.user}/Documents/.vault.kdbx";
    browsers = [ "librewolf" ];
    timeout = "30m";
  };

  home.shellAliases.pass = "kpass"; # ''kpass show "$(kpass ls -f | fzf)"'';
}
