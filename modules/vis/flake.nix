{
  description = "vis editor config";

  inputs.vis-lspc = {
    url = "gitlab:muhq/vis-lspc";
    flake = false;
  };

  inputs.vis-pairs = {
    url = "git+https://repo.or.cz/vis-pairs.git";
    flake = false;
  };

  inputs.vis-surround = {
    url = "git+https://repo.or.cz/vis-surround.git";
    flake = false;
  };

  inputs.vis-commentary = {
    url = "github:lutobler/vis-commentary";
    flake = false;
  };

  outputs = inputs: {
    homeManagerModules.default = import ./module.nix inputs;
  };
}
