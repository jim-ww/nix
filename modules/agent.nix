{ config, pkgs, ... }:
let
  tmux = "${config.programs.tmux.package}/bin/tmux";

  # Reads a pane's output and stores the state its agent reports with OSC 7501
  # in the pane option @agent. Runs outside the sandbox, so only known words
  # may reach the shell.
  status = pkgs.writeShellScript "agent-status" ''
    export LC_ALL=C
    exec ${pkgs.gawk}/bin/gawk -v pane="$1" -v tmux="${tmux} -S '$2'" '
      function focused(  cmd, line) {
        cmd = tmux " list-clients -f \"#{&&:#{==:#{pane_id}," pane "},#{m:*focused*,#{client_flags}}}\" -F focused"
        cmd | getline line
        close(cmd)
        return line ~ /^focused/
      }
      BEGIN { RS = "\033" }
      /^\]7501;/ && !/[;:]id=/ {
        if (!match($0, /state=(idle|working|blocked|done|error)/, s)) next
        state = s[1]
        if (state == "blocked" && match($0, /kind=(permission|question)/, k)) state = k[1]
        if (state == reported) next
        shown = state
        if (state == "idle" && reported != "" && !focused()) shown = "done"
        reported = state
        system(tmux " set -p -t " pane " @agent " shown)
      }
    '
  '';

  agent = pkgs.writeShellScriptBin "agent" ''
    [ "$#" -gt 0 ] || set -- opencode
    if [ -n "$TMUX" ] && [ -n "$TMUX_PANE" ]; then
      ${tmux} set -p -t "$TMUX_PANE" @agent idle
      ${tmux} pipe-pane -O -t "$TMUX_PANE" "${status} '#{pane_id}' '#{socket_path}'"
      trap '${tmux} pipe-pane -t "$TMUX_PANE"; ${tmux} set -pu -t "$TMUX_PANE" @agent' EXIT
    fi
    bwrap-cwd "$@"
  '';

  # Sandboxed clients can't use the clipboard manager protocols opencode reads
  # images with, so save the image outside the sandbox and paste its path.
  paste = pkgs.writeShellScript "agent-paste" ''
    tmux=(${tmux} -S "$2")
    wl_paste=${pkgs.wl-clipboard}/bin/wl-paste
    type="$("$wl_paste" --list-types 2>/dev/null | ${pkgs.gnugrep}/bin/grep -m1 -xE 'image/(png|jpeg|gif|webp)')"
    if [ -z "$type" ]; then
      exec "''${tmux[@]}" send-keys -t "$1" C-v
    fi
    dir="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/agent-clipboard"
    file="$(mktemp "$dir/XXXXXXXX.''${type#image/}")" || exit 1
    trap 'rm -f "$file"' EXIT
    "$wl_paste" --type "$type" >"$file" || exit 1
    "''${tmux[@]}" set-buffer -b "''${file##*/}" "$file" \; paste-buffer -dp -b "''${file##*/}" -t "$1"
    sleep 10
  '';

  seen = ''if -F "#{==:#{@agent},done}" "set -p @agent idle"'';
in
{
  home.packages = [ agent ];

  programs.tmux.extraConfig = ''
    set -g focus-events on

    set-hook -g client-attached '${seen}'
    set-hook -g client-focus-in '${seen}'
    set-hook -g client-session-changed '${seen}'
    set-hook -g session-window-changed '${seen}'

    bind -n C-v if -F "#{@agent}" "run -b \"${paste} '#{pane_id}' '#{socket_path}'\"" "send C-v"

    # Projects with the state of their agents.
    bind w choose-tree -Zs -F "#{?pane_format,#{pane_current_command},#{?window_format,#{window_name} #{@agent},#{W:#{P:#{?@agent,#{p11:@agent}#{pane_title} ,}}}}}"
  '';
}
