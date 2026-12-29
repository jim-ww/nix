{
  config,
  lib,
  pkgs,
  ...
}:
let
  port = "4096";
  url = "http://127.0.0.1:${port}";
  opencode = lib.getExe pkgs.opencode;
  bwrapCwd = "${config.home.profileDirectory}/bin/bwrap-cwd";

  # Paths inside the sandbox, where $HOME is ~/.cache/sandbox.
  withPassword = ''
    OPENCODE_PASSWORD="$(< "$HOME/.config/opencode/password")" || exit 1
    export OPENCODE_PASSWORD
  '';

  serve = pkgs.writeShellScript "opencode-serve" ''
    ${withPassword}
    exec ${opencode} serve --hostname 127.0.0.1 --port ${port}
  '';

  connect = pkgs.writeShellScript "opencode-connect" ''
    ${withPassword}
    exec ${opencode} --server ${url} "$@"
  '';

  daemon = pkgs.writeShellScript "opencode-daemon" ''
    set -euo pipefail
    dir="$HOME/.cache/sandbox/.config/opencode"
    mkdir -p "$dir"
    if [ ! -s "$dir/password" ]; then
      (umask 077; head -c 32 /dev/urandom | base64 -w0 > "$dir/password")
    fi
    cd "$HOME/Projects"
    exec ${bwrapCwd} ${serve}
  '';

  # Client of the daemon. It only sees ~/Projects, so anything outside gets a
  # private server.
  oc = pkgs.writeShellScriptBin "oc" ''
    case "$PWD/" in
      "$HOME"/Projects/*) BWRAP_HOST_PORT=${port} exec ${bwrapCwd} ${connect} "$@" ;;
      *) exec ${bwrapCwd} ${opencode} --standalone "$@" ;;
    esac
  '';
in
{
  home.packages = [ oc ];

  systemd.user.services.opencode = {
    Unit = {
      Description = "OpenCode server for ~/Projects";
      # Restarting would kill running agents.
      X-SwitchMethod = "keep-old";
    };
    Service = {
      ExecStart = daemon;
      Environment = [
        "PATH=${lib.makeBinPath [ pkgs.coreutils ]}"
        "TERM=${config.env.TERM or "xterm-256color"}"
        "LANG=C.UTF-8"
      ];
      Restart = "always";
      RestartSec = 5;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
