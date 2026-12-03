{
  description = "ttt editor with vim mode";

  inputs = {
    ttt.url = "github:eugenioenko/ttt/v1.14.0";
    ttt-vim = {
      url = "github:eugenioenko/ttt-vim";
      flake = false;
    };
  };

  outputs =
    { ttt, ttt-vim, ... }:
    {
      homeManagerModules.default = import ./module.nix {
        ttt-src = ttt;
        inherit ttt-vim;
      };
    };
}
