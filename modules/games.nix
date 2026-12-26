{ pkgs, ... }:
{
  programs.gamemode.enable = true;

  boot.kernelModules = [ "ntsync" ];

  programs.gamescope = {
    enable = true;
    capSysNice = true;
  };

  hardware.graphics.enable32Bit = true;

  environment.variables.PROTONPATH = pkgs.proton-ge-bin.steamcompattool;

  environment.systemPackages = [
    pkgs.umu-launcher
    pkgs.ryzenadj
  ];

  programs.steam = {
    enable = true;
    # protontricks.enable = true;
    extraCompatPackages = with pkgs; [
      proton-ge-bin
    ];
  };

}
