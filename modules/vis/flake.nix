{
  description = "vis editor config";

  inputs.vis-lspc = {
    url = "gitlab:muhq/vis-lspc";
    flake = false;
  };

  outputs =
    { vis-lspc, ... }:
    {
      homeManagerModules.default = import ./module.nix { inherit vis-lspc; };
    };
}
