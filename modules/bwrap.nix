# TODO:
# - use tmpfs for whole sandbox, only having /tmp with persistance?
# - if .git present in mounted pwd dir, then mount .git separately, read-only, to prevent code execution on pre-commit, etc
{
  pkgs,
  config,
  ...
}:
let
  # Mapped by pasta to the host resolver, which only listens on loopback.
  dnsAddr = "169.254.1.1";

  # Name and home the sandbox reports; neither is the host's.
  sandboxUser = "user";
  sandboxHome = "/home/${sandboxUser}";

  resolvConf = pkgs.writeText "sandbox-resolv.conf" ''
    nameserver ${dnsAddr}
    options edns0
  '';

  netRules = pkgs.writeText "sandbox.nft" ''
    table inet sandbox {
      chain output {
        type filter hook output priority 0; policy accept;
        oifname "lo" accept
        ip daddr ${dnsAddr} meta l4proto { tcp, udp } th dport 53 accept
        meta nfproto ipv6 reject
        ip daddr {
          0.0.0.0/8, 10.0.0.0/8, 100.64.0.0/10, 127.0.0.0/8, 169.254.0.0/16,
          172.16.0.0/12, 192.0.0.0/24, 192.168.0.0/16, 198.18.0.0/15,
          224.0.0.0/4, 240.0.0.0/4
        } reject
      }
    }
  '';

  # Runs a command in a network namespace that reaches the internet, but not
  # the host, LAN or tailnet. Ports it listens on are available on the host's
  # loopback. IPv6 is off, since LAN hosts have global addresses there. Without
  # explicit addresses, pasta copies the host's LAN address, interface name and
  # the router's MAC address.
  publicNet = pkgs.writeShellScript "public-net" ''
    exec ${pkgs.passt}/bin/pasta \
      --quiet --config-net --ipv4-only --no-map-gw \
      --address 10.0.2.15 --netmask 24 --gateway 10.0.2.2 --ns-ifname eth0 \
      --dns-forward ${dnsAddr} \
      --tcp-ports 127.0.0.1/auto --udp-ports none \
      --tcp-ns none --udp-ns none \
      --host-lo-to-ns-lo \
      -- ${pkgs.runtimeShell} -c \
      '${pkgs.nftables}/bin/nft -f ${netRules} && exec ${fakeUptime} "$@"' sh "$@"
  '';

  # Uptime and boot time identify a machine across sandboxes, so shift them by
  # up to 60 days. Needs CAP_SYS_TIME in the current user namespace.
  fakeUptime = pkgs.writeShellScript "fake-uptime" ''
    exec ${pkgs.util-linux}/bin/unshare --time \
      --boottime "$((RANDOM * 158 + RANDOM % 158))" -- "$@"
  '';

  noNet = pkgs.writeShellScript "no-net" ''
    exec ${pkgs.util-linux}/bin/unshare --map-root-user ${fakeUptime} "$@"
  '';

  # Arguments are read from a file, as /proc/1/cmdline is visible inside.
  runBwrap = pkgs.writeShellScript "run-bwrap" ''
    args="$1"
    shift
    exec ${pkgs.bubblewrap}/bin/bwrap --args 3 -- "$@" 3<"$args"
  '';

  # The only files from the host's /etc that are visible. Taken from
  # /etc/static, since links in /etc point there.
  etcFiles = [
    "alsa"
    "bash_logout"
    "bashrc"
    "fonts"
    "gai.conf"
    "host.conf"
    "inputrc"
    "man_db.conf"
    "nix"
    "pki/tls"
    "protocols"
    "rpc"
    "services"
    "ssl"
    "terminfo"
    "zoneinfo"
  ];

  fakeEtc = {
    "NIXOS" = "";
    "hostname" = "localhost\n";
    "hosts" = "127.0.0.1 localhost\n::1 localhost\n";
    "nsswitch.conf" = "passwd: files\ngroup: files\nshadow: files\nhosts: files dns\n";
    "os-release" = "ID=nixos\nNAME=NixOS\nPRETTY_NAME=NixOS\n";
    # The host's sources the store copy of set-environment, with every
    # exported setting.
    "profile" = ''
      if [ -n "''${__ETC_PROFILE_SOURCED-}" ]; then return; fi
      __ETC_PROFILE_SOURCED=1
      export __ETC_PROFILE_DONE=1
      if [ -n "''${BASH_VERSION-}" ]; then . /etc/bashrc; fi
    '';
  };

  etcArgs = [
    "--tmpfs"
    "/etc"
  ]
  ++ pkgs.lib.concatMap (f: [
    "--ro-bind-try"
    "/etc/static/${f}"
    "/etc/${f}"
  ]) etcFiles
  ++ pkgs.lib.concatLists (
    pkgs.lib.mapAttrsToList (name: text: [
      "--ro-bind"
      "${pkgs.writeText "sandbox-${name}" text}"
      "/etc/${name}"
    ]) fakeEtc
  )
  ++ [
    "--ro-bind"
    "${resolvConf}"
    "/etc/resolv.conf"
    "--ro-bind-try"
    "/etc/static/profiles/per-user/${config.user}"
    "/etc/profiles/per-user/${sandboxUser}"
    "--ro-bind"
    "$STATE_DIR/passwd"
    "/etc/passwd"
    "--ro-bind"
    "$STATE_DIR/group"
    "/etc/group"
    "--ro-bind"
    "$STATE_DIR/machine-id"
    "/etc/machine-id"
    "--symlink"
    "/etc/zoneinfo/UTC"
    "/etc/localtime"
    "--remount-ro"
    "/etc"
  ];

  # Same on every machine: 16 GiB, half of it available.
  meminfo = pkgs.writeText "sandbox-meminfo" ''
    MemTotal:       16777216 kB
    MemFree:         4194304 kB
    MemAvailable:    8388608 kB
    Buffers:               0 kB
    Cached:          4194304 kB
    SwapCached:            0 kB
    Active:          4194304 kB
    Inactive:        4194304 kB
    SwapTotal:             0 kB
    SwapFree:              0 kB
    Shmem:                 0 kB
    Slab:                  0 kB
    SReclaimable:          0 kB
    SUnreclaim:            0 kB
  '';

  # Opt out of telemetry, and keep the git user, branch, status and recent
  # commits out of Claude's context.
  privacyEnv = {
    DO_NOT_TRACK = "1";
    DISABLE_TELEMETRY = "1";
    DISABLE_ERROR_REPORTING = "1";
    CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "1";
    CLAUDE_CODE_DISABLE_GIT_INSTRUCTIONS = "1";
  };

  # Sets STATE_DIR, with files to bind into the sandbox, and PROC_ARGS, which
  # hide what /proc tells about the host. IDs are new on every start.
  hidePreamble = ''
    STATE_DIR="$(mktemp -d "''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/bwrap-XXXXXX")"
    trap 'rm -rf "$STATE_DIR"' EXIT
    tr -d '-' </proc/sys/kernel/random/uuid >"$STATE_DIR/machine-id"
    cat /proc/sys/kernel/random/uuid >"$STATE_DIR/boot_id"
    printf '%s\n' \
      "root:x:0:0::/root:/run/current-system/sw/bin/nologin" \
      "${sandboxUser}:x:$(id -u):$(id -g)::${sandboxHome}:/run/current-system/sw/bin/bash" \
      "nobody:x:65534:65534::/var/empty:/run/current-system/sw/bin/nologin" >"$STATE_DIR/passwd"
    printf '%s\n' "root:x:0:" "users:x:$(id -g):" "nogroup:x:65534:" >"$STATE_DIR/group"
    sed -E \
      -e 's/^(model name\s*: ).*/\1x86_64 CPU/' \
      -e 's/^(microcode\s*: ).*/\10x0/' \
      -e 's/^((model|stepping)\s*: ).*/\10/' \
      -e 's/^(cache size\s*: ).*/\11024 KB/' \
      -e 's/^(cpu MHz\s*: ).*/\12000.000/' \
      -e 's/^(bogomips\s*: ).*/\14000.00/' \
      /proc/cpuinfo >"$STATE_DIR/cpuinfo"
    echo core >"$STATE_DIR/core_pattern"
    : >"$STATE_DIR/empty"

    PROC_ARGS=(
      --ro-bind "$STATE_DIR/boot_id" /proc/sys/kernel/random/boot_id
      --ro-bind "$STATE_DIR/cpuinfo" /proc/cpuinfo
      --ro-bind "$STATE_DIR/core_pattern" /proc/sys/kernel/core_pattern
      --ro-bind ${meminfo} /proc/meminfo
    )
    for f in buddyinfo cmdline config.gz consoles crypto devices diskstats fb interrupts iomem \
      ioports misc modules pagetypeinfo partitions schedstat softirqs swaps vmstat zoneinfo; do
      [ -e "/proc/$f" ] && PROC_ARGS+=(--ro-bind "$STATE_DIR/empty" "/proc/$f")
    done
    for d in acpi asound bus driver fs irq scsi; do
      [ -d "/proc/$d" ] && PROC_ARGS+=(--tmpfs "/proc/$d" --remount-ro "/proc/$d")
    done
  '';

  baseArgs = [
    "--clearenv"
    "--ro-bind"
    "/usr"
    "/usr"
    "--ro-bind"
    "/nix/store"
    "/nix/store"
    "--ro-bind-try"
    "/nix/var/nix/daemon-socket"
    "/nix/var/nix/daemon-socket"
    "--setenv"
    "NIX_REMOTE"
    "daemon"
    "--ro-bind"
    "/run/current-system/sw"
    "/run/current-system/sw"
    "--symlink"
    "/usr/lib"
    "/lib"
    "--symlink"
    "${pkgs.glibc}/lib64/ld-linux-x86-64.so.2"
    "/lib64/ld-linux-x86-64.so.2"
    "--symlink"
    "/usr/sbin"
    "/sbin"
    "--dir"
    "/bin"
    "--symlink"
    "/usr/bin/env"
    "/bin/env"
    "--symlink"
    "${pkgs.bash}/bin/sh"
    "/bin/sh"
    "--proc"
    "/proc"
    "--dev"
    "/dev"
    "--tmpfs"
    "/tmp"
    "--unshare-all"
    "--unshare-user"
    "--uid"
    "$(id -u)"
    "--gid"
    "$(id -g)"
    "--disable-userns"
    "--die-with-parent"
    "--cap-drop"
    "ALL"
    "--hostname"
    "localhost"
    "--setenv"
    "PATH"
    "${pkgs.gitMinimal}/bin:/etc/profiles/per-user/${sandboxUser}/bin:/run/current-system/sw/bin:/usr/bin:/usr/sbin"
    "--setenv"
    "HOME"
    "${sandboxHome}"
    "--setenv"
    "USER"
    "${sandboxUser}"
    "--setenv"
    "LOGNAME"
    "${sandboxUser}"
    "--setenv"
    "SHELL"
    "/run/current-system/sw/bin/bash"
    "--setenv"
    "TERM"
    "xterm-256color"
    "--setenv"
    "LANG"
    "en_US.UTF-8"
    "--setenv"
    "LOCALE_ARCHIVE"
    "/run/current-system/sw/lib/locale/locale-archive"
    "--setenv"
    "TZDIR"
    "/etc/zoneinfo"
    "--setenv"
    "TERMINFO_DIRS"
    "/etc/terminfo"
    "--setenv"
    "EDITOR"
    "${config.editor}"
    "--setenv"
    "VISUAL"
    "${config.editor}"
    "--setenv"
    "XDG_CACHE_HOME"
    "${sandboxHome}/.cache"
  ]
  ++ pkgs.lib.concatLists (
    pkgs.lib.mapAttrsToList (name: value: [
      "--setenv"
      name
      value
    ]) privacyEnv
  )
  ++ etcArgs;

  homeBinds = [
    ''--bind "$HOME/.cache/sandbox" "${sandboxHome}"''
    ''--bind "/state$HOME/.claude" "${sandboxHome}/.claude"''
    ''--bind "/state$HOME/.claude.json" "${sandboxHome}/.claude.json"''
    ''--bind "/persistent$HOME/.local/share/itpec-sensei" "${sandboxHome}/.local/share/itpec-sensei"''
    ''--ro-bind-try "$HOME/.config/git" "${sandboxHome}/.config/git"''
    ''--ro-bind-try "$HOME/.config/jj/config.toml" "${sandboxHome}/.config/jj/config.toml"''
    ''--ro-bind-try "$HOME/.config/jj/conf.d" "${sandboxHome}/.config/jj/conf.d"''
    ''--ro-bind-try "$HOME/.config/opencode/opencode.json" "${sandboxHome}/.config/opencode/opencode.json"''
    ''--ro-bind-try "$HOME/.config/opencode/cli.json" "${sandboxHome}/.config/opencode/cli.json"''
    ''--dir "${sandboxHome}/.local/share/gnupg"''
  ];

  wlSandboxSocket =
    pkgs.runCommandCC "wl-sandbox-socket"
      {
        nativeBuildInputs = [
          pkgs.pkg-config
          pkgs.wayland-scanner
        ];
        buildInputs = [ pkgs.wayland ];
        meta.mainProgram = "wl-sandbox-socket";
      }
      ''
        xml=${pkgs.wayland-protocols}/share/wayland-protocols/staging/security-context/security-context-v1.xml
        wayland-scanner client-header "$xml" security-context-v1-client-protocol.h
        wayland-scanner private-code "$xml" security-context-v1-protocol.c
        mkdir -p $out/bin
        $CC -O2 -Wall -I. -o $out/bin/wl-sandbox-socket \
          ${./bwrap/wl-sandbox-socket.c} security-context-v1-protocol.c \
          $(pkg-config --cflags --libs wayland-client)
      '';

  mkGuiPreamble = talk: ''
    ${hidePreamble}
    RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    WAYLAND_SOCK="$RUNTIME_DIR/bwrap-wayland-$$"
    DBUS_PROXY_SOCKET="$RUNTIME_DIR/bwrap-dbus-$$"

    ${pkgs.xdg-dbus-proxy}/bin/xdg-dbus-proxy \
      "$DBUS_SESSION_BUS_ADDRESS" "$DBUS_PROXY_SOCKET" \
      --filter \
      ${pkgs.lib.concatMapStrings (n: "--talk=${n} ") talk}&
    DBUS_PROXY_PID=$!
    WAYLAND_PID=
    if [ -S "$RUNTIME_DIR/''${WAYLAND_DISPLAY:-wayland-0}" ]; then
      ${pkgs.lib.getExe wlSandboxSocket} "$WAYLAND_SOCK" &
      WAYLAND_PID=$!
    fi
    trap 'kill "$DBUS_PROXY_PID" $WAYLAND_PID 2>/dev/null; rm -rf "$DBUS_PROXY_SOCKET" "$WAYLAND_SOCK" "$STATE_DIR"' EXIT
    for _ in $(seq 1 50); do [ -S "$DBUS_PROXY_SOCKET" ] && break; sleep 0.1; done
    while [ -n "$WAYLAND_PID" ] && [ ! -S "$WAYLAND_SOCK" ] && kill -0 "$WAYLAND_PID" 2>/dev/null; do sleep 0.02; done

    GUI_ARGS=(
      --dir "$RUNTIME_DIR"
      --bind "$DBUS_PROXY_SOCKET" "$RUNTIME_DIR/bus"
      --setenv DBUS_SESSION_BUS_ADDRESS "unix:path=$RUNTIME_DIR/bus"
      --setenv XDG_RUNTIME_DIR "$RUNTIME_DIR"
    )
    if [ -S "$WAYLAND_SOCK" ]; then
      GUI_ARGS+=(--ro-bind "$WAYLAND_SOCK" "$RUNTIME_DIR/wayland-0" --setenv WAYLAND_DISPLAY wayland-0)
    fi
  '';

  guiPreamble =
    mkGuiPreamble [
      "org.freedesktop.Notifications"
    ]
    + ''
      # Playback only, see pipewire.nix.
      if [ -S "$RUNTIME_DIR/pulse/sandbox" ]; then
        GUI_ARGS+=(--ro-bind "$RUNTIME_DIR/pulse/sandbox" "$RUNTIME_DIR/pulse/native")
      fi

      # Images pasted into agent panes, see agent.nix.
      mkdir -p "$RUNTIME_DIR/agent-clipboard"
      GUI_ARGS+=(--ro-bind "$RUNTIME_DIR/agent-clipboard" "$RUNTIME_DIR/agent-clipboard")
    '';

  mkBwrap =
    {
      name,
      net,
      cwdBind,
    }:
    let
      args = baseArgs ++ (if net then [ "--share-net" ] else [ ]);
      argsStr = builtins.concatStringsSep " " (map (a: "\"${a}\"") args);
      bindsStr = builtins.concatStringsSep " \\\n      " homeBinds;
      netWrapper = if net then publicNet else noNet;
    in
    if cwdBind then
      pkgs.writeShellScriptBin name ''
        mkdir -p "$HOME/.cache/sandbox"
        if [ "$PWD" = "$HOME" ]; then
          echo "refusing to bind-mount your entire home directory into the sandbox; cd into a subdirectory first" >&2
          exit 1
        fi
        case "$PWD" in
          "$HOME"/*) CWDPATH="''${PWD#$HOME/}" ;;
          /*) CWDPATH="''${PWD#/}" ;;
          *) CWDPATH="$PWD" ;;
        esac
        SANDBOX_BASE="$HOME/.cache/sandbox"
        TARGET="$SANDBOX_BASE/$CWDPATH"
        mkdir -p "$TARGET"
        exec {CWD_LOCKFD}<"$TARGET"
        ${pkgs.util-linux}/bin/flock -s "$CWD_LOCKFD"
        ${guiPreamble}
        printf '%s\0' \
          ${argsStr} \
          ${bindsStr} \
          "''${PROC_ARGS[@]}" \
          "''${GUI_ARGS[@]}" \
          --bind "$PWD" "${sandboxHome}/$CWDPATH" \
          --chdir "${sandboxHome}/$CWDPATH" \
          >"$STATE_DIR/args"
        ${netWrapper} ${runBwrap} "$STATE_DIR/args" "''${@:-bash}"
        STATUS=$?
        if ${pkgs.util-linux}/bin/flock -xn "$CWD_LOCKFD"; then
          rmdir "$TARGET" 2>/dev/null
          d="$(dirname "$TARGET")"
          # Removing a mountpoint detaches it in other sandboxes, so skip
          # directories another sandbox holds locked.
          while [ "$d" != "$SANDBOX_BASE" ]; do
            ${pkgs.util-linux}/bin/flock -xn "$d" rmdir "$d" 2>/dev/null || break
            d="$(dirname "$d")"
          done
        fi
        exit "$STATUS"
      ''
    else
      pkgs.writeShellScriptBin name ''
        mkdir -p "$HOME/.cache/sandbox"
        ${guiPreamble}
        printf '%s\0' \
          ${argsStr} \
          ${bindsStr} \
          "''${PROC_ARGS[@]}" \
          "''${GUI_ARGS[@]}" \
          --chdir "$HOME" \
          >"$STATE_DIR/args"
        ${netWrapper} ${runBwrap} "$STATE_DIR/args" "''${@:-bash}"
      '';

  # Ephemeral-home sandbox: $HOME is disk-backed under ~/.cache/sandbox, no
  # access to real files anywhere else.
  bwrap = mkBwrap {
    name = "bwrap";
    net = true;
    cwdBind = false;
  };

  # Same sandbox home, plus the real $PWD rw-bound as a same-named dir,
  # and that's where the sandbox starts.
  bwrapCwd = mkBwrap {
    name = "bwrap-cwd";
    net = true;
    cwdBind = true;
  };

  bwrapCwdOffline = mkBwrap {
    name = "bwrap-cwd-offline";
    net = false;
    cwdBind = true;
  };

  bwrapUmu = pkgs.writeShellScriptBin "bwrap-umu" ''
    if [ "$#" -eq 0 ]; then
      echo "usage: cd ~/Games/<game> && bwrap-umu <game.exe | setup.exe | winetricks ...> [args]" >&2
      exit 1
    fi
    REAL_PWD="$(realpath "$PWD")"
    case "$(realpath "$HOME")/" in
      "''${REAL_PWD%/}/"*)
        echo "refusing to bind-mount a directory containing your home into the sandbox; cd into the game directory first" >&2
        exit 1
        ;;
    esac

    GAMES_DIR="$(realpath "$HOME/Games")"
    UMU_DIR="$GAMES_DIR/umu"
    GAME_HOME="$HOME/.cache/sandbox-umu"
    GAME_ROOT="$REAL_PWD"
    GAME_NAME=""
    case "$REAL_PWD/" in
      "$UMU_DIR"/*)
        echo "run from the game directory, not from $UMU_DIR" >&2
        exit 1
        ;;
      "$GAMES_DIR"/?*/)
        GAME_NAME="''${REAL_PWD#"$GAMES_DIR"/}"
        GAME_NAME="''${GAME_NAME%%/*}"
        GAME_ROOT="$GAMES_DIR/$GAME_NAME"
        ;;
    esac
    if [ -n "''${WINEPREFIX:-}" ]; then
      PREFIX="$(realpath -m "''${WINEPREFIX/#\~/$HOME}")"
    elif [ -n "$GAME_NAME" ]; then
      PREFIX="$UMU_DIR/$GAME_NAME"
    else
      echo "run from inside $GAMES_DIR/<game>, or set WINEPREFIX" >&2
      exit 1
    fi
    case "$PREFIX" in
      "$UMU_DIR"/*) ;;
      *)
        echo "WINEPREFIX must be inside $UMU_DIR" >&2
        exit 1
        ;;
    esac
    mkdir -p "$GAME_HOME" "$PREFIX" "$HOME/.local/share/umu"

    ${mkGuiPreamble [
      "org.freedesktop.Notifications"
      "org.freedesktop.ScreenSaver"
    ]}

    # Games need to see the hardware, so only hide what identifies the machine.
    EXTRA_ARGS=(
      --ro-bind "$STATE_DIR/machine-id" /etc/machine-id
      --ro-bind "$STATE_DIR/boot_id" /proc/sys/kernel/random/boot_id
      --ro-bind "$STATE_DIR/empty" /proc/cmdline
    )
    if [ -d /sys/devices/virtual/dmi ]; then
      EXTRA_ARGS+=(--tmpfs /sys/devices/virtual/dmi)
    fi
    if [ -d /tmp/.X11-unix ]; then
      EXTRA_ARGS+=(--ro-bind /tmp/.X11-unix /tmp/.X11-unix --setenv DISPLAY "''${DISPLAY:-:0}")
    fi
    if [ -n "$XAUTHORITY" ] && [ -f "$XAUTHORITY" ]; then
      EXTRA_ARGS+=(--ro-bind "$XAUTHORITY" "$XAUTHORITY" --setenv XAUTHORITY "$XAUTHORITY")
    fi
    if [ -S "$RUNTIME_DIR/pipewire-0" ]; then
      EXTRA_ARGS+=(--ro-bind "$RUNTIME_DIR/pipewire-0" "$RUNTIME_DIR/pipewire-0")
    fi
    if [ -S "$RUNTIME_DIR/pulse/native" ]; then
      EXTRA_ARGS+=(--ro-bind "$RUNTIME_DIR/pulse/native" "$RUNTIME_DIR/pulse/native" --setenv PULSE_SERVER "unix:$RUNTIME_DIR/pulse/native")
    fi
    for d in /dev/dri /dev/input /dev/ntsync /dev/hidraw* /dev/nvidia*; do
      [ -e "$d" ] && EXTRA_ARGS+=(--dev-bind "$d" "$d")
    done
    while IFS='=' read -r -d "" v _; do
      case "$v" in
        GAMEID | STORE | PROTONPATH | UMU_* | PROTON_* | DXVK_* | VKD3D_* | WINE* | MANGOHUD* | SDL_* | LC_* | __GL_* | MESA_* | RADV_*)
          EXTRA_ARGS+=(--setenv "$v" "''${!v}")
          ;;
      esac
    done < <(env -0)
    EXTRA_ARGS+=(--setenv WINEPREFIX "$PREFIX")
    if [ -f "$1" ]; then
      EXE_DIR="$(dirname "$(realpath "$1")")"
      case "$EXE_DIR/" in
        "$GAMES_DIR"/* | "$(realpath "$HOME/Downloads")"/*) ;;
        *)
          case "$(realpath "$HOME")/" in
            "''${EXE_DIR%/}/"*) ;;
            *) EXTRA_ARGS+=(--ro-bind "$EXE_DIR" "$EXE_DIR") ;;
          esac
          ;;
      esac
    fi

    #${pkgs.gamemode}/bin/gamemoded -r"$$" >/dev/null 2>&1

    ${pkgs.bubblewrap}/bin/bwrap \
      --ro-bind /nix /nix \
      --ro-bind /etc /etc \
      --ro-bind /sys /sys \
      --ro-bind /run/current-system /run/current-system \
      --ro-bind /run/systemd/resolve /run/systemd/resolve \
      --ro-bind-try /run/opengl-driver /run/opengl-driver \
      --ro-bind-try /run/opengl-driver-32 /run/opengl-driver-32 \
      --ro-bind-try /run/udev /run/udev \
      --ro-bind /usr /usr \
      --symlink /usr/lib /lib \
      --symlink /usr/lib64 /lib64 \
      --symlink /usr/sbin /sbin \
      --dir /bin \
      --symlink /usr/bin/env /bin/env \
      --symlink ${pkgs.bash}/bin/sh /bin/sh \
      --proc /proc \
      --dev /dev \
      --tmpfs /dev/shm \
      --tmpfs /tmp \
      --unshare-user \
      --unshare-pid \
      --unshare-uts \
      --unshare-cgroup-try \
      --die-with-parent \
      --new-session \
      --hostname localhost \
      --clearenv \
      --setenv PATH "/etc/profiles/per-user/${config.user}/bin:/run/current-system/sw/bin:/usr/bin" \
      --setenv HOME "$HOME" \
      --setenv USER "$USER" \
      --setenv LANG "$LANG" \
      --setenv XDG_CACHE_HOME "$HOME/.cache" \
      --bind "$GAME_HOME" "$HOME" \
      --ro-bind-try "$HOME/Games" "$HOME/Games" \
      --ro-bind-try "$HOME/Downloads" "$HOME/Downloads" \
      --bind "$UMU_DIR" "$UMU_DIR" \
      --bind "$HOME/.local/share/umu" "$HOME/.local/share/umu" \
      --bind "$GAME_ROOT" "$GAME_ROOT" \
      --chdir "$REAL_PWD" \
      "''${GUI_ARGS[@]}" \
      "''${EXTRA_ARGS[@]}" \
      -- \
      umu-run "$@"
  '';
in
{
  home.packages = [
    # bwrap
    bwrapCwd
    bwrapCwdOffline
    bwrapUmu
  ];
}
