{ config, ... }:
{
  services.kpass = {
    enable = true;
    database = "/home/${config.user}/Documents/.vault.kdbx";
    browsers = [ "librewolf" ];
    timeout = "30m";
  };

  home.shellAliases.pass = "kpass";
}
