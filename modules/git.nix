{ config, pkgs, ... }:
let
  username = config.gitUsername;
  email = config.gitEmail;
in
{
  programs.git = {
    enable = true;
    package = pkgs.gitMinimal;
    signing.format = "openpgp";
    # refuse to push unsigned commits
    hooks.pre-push = pkgs.writeShellScript "pre-push" ''
      set -eo pipefail
      while read -r _ sha _; do
        [[ $sha =~ ^0+$ ]] && continue # branch deletion
        unsigned+=$(git log --format='%G? %h %s' "$sha" --not --remotes | sed -n 's/^N /\n  /p')
      done
      [ -z "$unsigned" ] || { echo "unsigned commits:$unsigned" >&2; exit 1; }
    '';
    ignores = [
      "CLAUDE.md"
      "CLAUDE.local.md"
      ".claude/settings.local.json"
    ];
    settings = {
      user.name = username;
      user.email = email;
      pull.rebase = true;

      color.ui = true;
      push.autoSetupRemote = true;
      init.defaultBranch = "main";
      safe.directory = [ config.flakeDir ];
      url."ssh://git@github.com/${username}".insteadOf = "https://github.com/${username}";

      user.signingkey = config.gpgKeyID;
      commit.gpgsign = true; # sign all commits by default

      submodule.recurse = true;
      push.recurseSubmodules = "on-demand";
    };
  };
}
