{
  inputs,
  config,
  lib,
  ...
}:
{
  options.hm = lib.mkOption {
    type = lib.types.deferredModule;
    default = { };
  };

  config = {
    home-manager.users.${config.user} = config.hm;

    hm = {
      imports = [
        ./prefs.nix
        ./modules/git.nix
        ./modules/gpg.nix
        ./modules/mpd.nix
        ./modules/rmpc
        ./modules/lf.nix
        ./modules/battery-low.nix
        ./modules/librewolf.nix
        ./modules/jujutsu.nix
        ./modules/zathura.nix
        ./modules/direnv.nix
        ./modules/tmux.nix
        ./modules/fzf.nix
        ./modules/tealdeer.nix
        ./modules/servers-healthcheck.nix
        ./modules/bwrap.nix
        ./modules/pnpm.nix
        ./modules/theme.nix
        ./modules/kage.nix
        ./modules/imv.nix
        ./modules/kpass.nix
        ./modules/shiraberu.nix
        ./modules/opencode.nix
        inputs.vis.homeManagerModules.default
        inputs.vii.homeManagerModules.default
        ./modules/vii.nix
        ./modules/wayland
        inputs.kage.homeManagerModules.default
        inputs.kpass.homeManagerModules.default
        inputs.shiraberu.homeManagerModules.default
      ];

      stylix.targets.fzf.enable = false;
      stylix.targets.qt.enable = false;
      stylix.targets.rofi.enable = false;
      programs.btop.enable = true;
      vis.python.enable = true;
      programs.vii.languages.python.enable = true;

      home.sessionVariables = config.env;
      home.shellAliases = config.shellAliases;

      home.username = config.user;
      home.homeDirectory = "/home/${config.user}";
      home.stateVersion = "24.05";
    };
  };
}
