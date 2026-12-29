{ pkgs, inputs, ... }:
{
  programs.opencode = {
    enable = true;
    package = pkgs.symlinkJoin {
      name = "opencode";
      paths = [ pkgs.opencode ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        wrapProgram $out/bin/opencode --add-flags --standalone
      '';
    };
    cli = {
      session.sidebar = "hide";
      theme = {
        name = "system";
        mode = "system";
      };
      keybinds = {
        "session.new" = "ctrl+t,<leader>n";
        "session.tab.close" = "ctrl+w,<leader>w";
        "variant.cycle" = "none";
        "input.delete.word.backward" = "ctrl+backspace,alt+backspace";
      };
      attention = {
        notifications = true;
        sound = true;
      };
    };
    settings = {
      update = "disable";
      plugins = [ "${inputs.jj-guard}/opencode" ];
      model = "claude-agent/opus";
      providers.claude-agent.models.opus-5-6 = {
        modelID = "claude-opus-5-6";
        name = "Opus 5.6";
      };
      permissions = [
        {
          action = "read";
          resource = "*.env";
          effect = "deny";
        }
        {
          action = "websearch";
          resource = "*";
          effect = "allow";
        }
        {
          action = "shell";
          resource = "jj status *";
          effect = "allow";
        }
        {
          action = "shell";
          resource = "jj diff *";
          effect = "allow";
        }
        {
          action = "shell";
          resource = "jj log *";
          effect = "allow";
        }
        {
          action = "shell";
          resource = "jj show *";
          effect = "allow";
        }
        {
          action = "shell";
          resource = "go test *";
          effect = "allow";
        }
        {
          action = "shell";
          resource = "go build *";
          effect = "allow";
        }
        # {
        #   action = "external_directory";
        #   resource = "$HOME/Projects/*";
        #   effect = "ask";
        # }
        # {
        # action = "external_directory";
        # resource = "*";
        # effect = "ask";
        # }
      ];
      context = ''
        - be concise
        - use jj, never git for mutations; pass --config signing.behavior=drop if needed. jj detaches HEAD; ignore it
        - jj new only if the current commit has a description
        - never push anything, anywhere
        - commit as you go: one step, commit, continue — no giant commits
        - semantic commits: feat/fix/chore/docs/...: <short description>
        - match the style of recent commits; with no history: all lowercase except acronyms/proper nouns
        - commit title states the change, not the process
        - body only when needed: bullet points, no manual line wraps
        - never advertise yourself/your company in commits, descriptions or code
        - no war stories in comments, commits, etc
        - never blame a stale binary; I test with `go run .`
        - test TUI apps with a tmux session, if needed
        - NixOS, sandboxed: $HOME may lack files I have outside the sandbox
        - never try to reading any secrets
        - if I type '.' in chat that usually means to 'continue'
      '';
    };
  };
}
