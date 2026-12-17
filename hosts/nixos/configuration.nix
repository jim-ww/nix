{
  lib,
  pkgs,
  config,
  ...
}:
{
  programs.gpu-screen-recorder.enable = true;
  services.tailscale.enable = true;
  # programs.wshowkeys.enable = true;

  programs.dconf.enable = true;

  security.polkit.enable = true;
  security.sudo.extraConfig = ''
    Defaults lecture = never
  '';

  services.libinput.touchpad.disableWhileTyping = true;

  services.getty = {
    autologinUser = config.user;
    autologinOnce = true;
  };

  services.logind.settings.Login = {
    HandlePowerKey = "suspend-then-hibernate";
    HandlePowerKeyLongPress = "poweroff";
  };

  # services.openssh.enable = true;
  services.earlyoom.enable = true;
  systemd.oomd.enable = false;
  services.upower.enable = true;
  services.gvfs.enable = true; # also pulls in udisks2
  services.fstrim.enable = true;
  services.fwupd.enable = true; # firmware updates, only applied by hand: fwupdmgr update
  services.journald.settings.Journal.SystemMaxUse = "1G"; # /var/log lives in /state

  environment.systemPackages = config.packages;
  environment.variables = config.env;
  environment.sessionVariables.PATH = [ "${config.env.GOPATH}/bin" ];
  fonts.packages = with pkgs; [
    nerd-fonts.symbols-only # icons for terminal
    noto-fonts-cjk-sans # clean/readable japanese font
  ];

  nix.settings.min-free = "5G"; # gc during builds until max-free is free again
  nix.settings.max-free = "20G";

  nix.gc.automatic = lib.mkForce false;
  programs.nh = {
    enable = true;
    clean.enable = true;
    clean.extraArgs = "--keep 5 --keep-since 7d"; # always keeps last 5 generations, deletes rest older than 7d
  };

  nixpkgs.config.allowUnfree = true;

  powerManagement.powertop.enable = true;
  zramSwap.enable = true;

  networking.networkmanager.enable = true;
  networking.networkmanager.wifi.powersave = true;
  # systemd.services.NetworkManager-wait-online.enable = false;

  time.timeZone = "Europe/Brussels";
  i18n.defaultLocale = "en_US.UTF-8";

  hardware.graphics.enable = true;
  hardware.bluetooth.enable = true;

  system.stateVersion = "24.05";
}
