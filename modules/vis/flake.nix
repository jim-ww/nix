{
  description = "vis editor config";

  outputs = _: {
    homeManagerModules.default = import ./module.nix { };
  };
}
