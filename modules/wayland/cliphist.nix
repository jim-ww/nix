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

  # wl-paste --watch exits with an error whenever the compositor goes away.
  # Without a delay and with the default start limit, a teardown/relogin race
  # can hit StartLimitBurst and leave the watcher failed for the next session.
  systemd.user.services = lib.genAttrs [ "cliphist" "cliphist-images" ] (_: {
    Unit.StartLimitIntervalSec = 0;
    Service = {
      Restart = lib.mkForce "always";
      RestartSec = 1;
    };
  });
}
