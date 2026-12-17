{
  pkgs,
  config,
  lib,
  ...
}:
let
  home = "/home/${config.user}";
  documents = "${home}/Documents";

  term = "foot";

  # all WM-agnostic helper scripts and spawn actions (wallpaper tools,
  # status bar, calculator/translator, screenshot, launcher, etc.) live
  # alongside the other shared wayland modules instead of here, so they
  # can be reused if this ever switches away from dwl.
  wl = import ../scripts.nix {
    inherit
      pkgs
      lib
      term
      home
      documents
      ;
    inherit (config) flakeDir;
    editor = config.editor;
    umountPersonal = config.shellAliases.umount-personal;
    base16 = config.lib.stylix.colors;
  };
  base16 = config.lib.stylix.colors;

  logoutCmd = ''touch "''${XDG_RUNTIME_DIR}/dwl-stop"; systemctl --user stop dwl-session.target; loginctl terminate-session "$XDG_SESSION_ID" 2>/dev/null; kill -TERM $PPID'';

  dwl = import ./package.nix {
    inherit
      pkgs
      lib
      wl
      base16
      term
      logoutCmd
      ;
    inherit (config) browser;
  };

  fcitx5 = config.i18n.inputMethod.package;

  guardF = pattern: cmd: "${pkgs.procps}/bin/pgrep -f '${pattern}' >/dev/null || ${cmd} &";

  sessionService =
    {
      exec,
      unit ? { },
      service ? { },
    }:
    {
      Unit = {
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
      }
      // unit;
      Service = {
        ExecStart = exec;
        Restart = "on-failure";
        RestartSec = 2;
      }
      // service;
      Install.WantedBy = [ "graphical-session.target" ];
    };

  sessionServices = {
    dwlb = sessionService {
      exec = "${lib.getExe wl.dwlbPatched} -font \"monospace,Symbols Nerd Font Mono:size=11\" -ipc -custom-title -hide-vacant-tags -vertical-padding 0 -active-fg-color \"#${base16.base00}\" -active-bg-color \"#${base16.base0C}\" -occupied-fg-color \"#${base16.base05}\" -occupied-bg-color \"#${base16.base02}\" -inactive-fg-color \"#${base16.base04}\" -inactive-bg-color \"#${base16.base01}\" -urgent-fg-color \"#${base16.base00}\" -urgent-bg-color \"#${base16.base08}\" -middle-bg-color \"#${base16.base00}\" -middle-bg-color-selected \"#${base16.base01}\"";
    };
    wl-status = sessionService {
      exec = lib.getExe wl.status;
      unit.After = [
        "graphical-session.target"
        "dwlb.service"
      ];
      service.ExecStartPre = "${lib.getExe' pkgs.coreutils "sleep"} 1";
    };
    mako = sessionService {
      exec = lib.getExe pkgs.mako;
      service = {
        Type = "dbus";
        BusName = "org.freedesktop.Notifications";
      };
    };
    wl-wallpaper-daemon = sessionService { exec = lib.getExe wl.wallpaperDaemon; };
    wl-clip-persist = sessionService {
      exec = "${lib.getExe' pkgs.wl-clip-persist "wl-clip-persist"} --clipboard regular";
    };
    polkit-agent = sessionService {
      exec = "${pkgs.mate-polkit}/libexec/polkit-mate-authentication-agent-1";
    };
  };

  startup = pkgs.writeShellScript "dwl-startup" (
    lib.concatStringsSep "\n" [
      "exec >>\"\${XDG_RUNTIME_DIR:-/tmp}/dwl-startup.log\" 2>&1"
      "set -x"

      "systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE"
      # graphical-session.target refuses manual start; bind a session target
      # to it so starting that pulls it in instead.
      "systemctl --user start --no-block dwl-session.target"

      "cliphist wipe &"
      # (guardX "keepassxc" "${lib.getExe pkgs.keepassxc} --minimized")
      (guardF "${lib.getExe pkgs.lf} -server" "${lib.getExe pkgs.lf} -server")
      "${lib.getExe' fcitx5 "fcitx5"} -d --replace"
    ]
  );

in
{
  programs.dwl = {
    enable = true;

    package = pkgs.symlinkJoin {
      name = "dwl-wrapped";
      paths = [ dwl ];
      nativeBuildInputs = [ pkgs.makeWrapper ];

      postBuild = ''
        wrapProgram $out/bin/dwl --add-flags "-s '${startup}'"
      '';

      meta.mainProgram = "dwl";
    };

    extraSessionCommands = lib.concatStringsSep "\n" [
      "export XDG_CURRENT_DESKTOP=dwl"
      "export XDG_SESSION_TYPE=wayland"
    ];
  };

  services.speechd.enable = false;

  services.xserver.desktopManager.runXdgAutostartIfNone = true;

  xdg.portal = {
    enable = true;
    wlr.enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];

    config.dwl = lib.mkForce {
      default = [ "gtk" ];
      "org.freedesktop.impl.portal.ScreenCast" = "wlr";
      "org.freedesktop.impl.portal.Screenshot" = "wlr";
      "org.freedesktop.impl.portal.Inhibit" = "none";
    };
  };

  environment.etc."xdg/dwl-session".text = lib.mkForce ''
    #!${pkgs.runtimeShell}

    ${config.programs.dwl.extraSessionCommands}

    stopfile="''${XDG_RUNTIME_DIR:-/tmp}/dwl-stop"

    ${lib.getExe config.programs.dwl.package} \
      2>>"''${XDG_RUNTIME_DIR:-/tmp}/dwl.log"

    systemctl --user stop dwl-session.target

    if [ -e "$stopfile" ]; then
      rm -f "$stopfile"
    else
      exec /etc/xdg/dwl-session
    fi
  '';

  environment.loginShellInit = ''
    if [[ "$(tty)" == /dev/tty1 ]]; then
      [ -n "''${ZSH_VERSION-}" ] && setopt null_glob
      for f in /etc/profile.d/*.sh; do
        [ -e "$f" ] || continue
        . "$f"
      done

      # home-manager's session variables (e.g. BEMENU_OPTS) live in
      # ~/.profile, which normal login shells source after /etc/profile.
      # We exec away below before bash gets to do that, so source it
      # ourselves.
      f="/etc/profiles/per-user/$USER/etc/profile.d/hm-session-vars.sh"
      [ -r "$f" ] && . "$f"

      exec /etc/xdg/dwl-session
    fi
  '';

  security.pam.services.swaylock = { };

  hm =
    { pkgs, lib, ... }:
    {
      systemd.user.services = sessionServices;

      systemd.user.targets."dwl-session" = {
        Unit = {
          Description = "dwl compositor session";
          BindsTo = [ "graphical-session.target" ];
          Before = [ "graphical-session.target" ];
        };
      };

      home.packages = with pkgs; [
        xdg-utils
        wl-clipboard
        wl-clip-persist
        wf-recorder
        libnotify
        mpc
        swaybg
        brightnessctl
        pamixer
        pulsemixer
        wl.dwlbPatched
        wl.record
        wl.dic
      ];

      programs.swaylock.enable = true;
    };
}
