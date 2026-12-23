{
  description = "vii editor config";

  inputs.vii = {
    url = "git+file:///home/jim/Projects/nix/vii";
    flake = false;
  };

  outputs = inputs: {
    homeManagerModules.default = import ./module.nix inputs;
  };
}
