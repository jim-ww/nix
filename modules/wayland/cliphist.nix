{ pkgs, lib, ... }:
let
  cliphist = pkgs.writeShellScriptBin "cliphist" ''
    db_dir="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    exec ${lib.getExe pkgs.cliphist} -db-path "$db_dir/cliphist/db" "$@"
  '';
in
{
  services.cliphist = {
    enable = true;
    package = cliphist;
    extraOptions = [
      "-max-items"
      "30"
    ];
  };
}
