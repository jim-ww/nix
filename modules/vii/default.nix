# vii set up as an IDE, configured through vii's home-manager module
# (programs.vii), with the key habits of the vis setup.
{ pkgs, ... }:
let
  # Fallback biome configs for projects without their own: tailwind class
  # sorting, HTML formatting, full Svelte support.
  sortClasses = {
    html.experimentalFullSupportEnabled = true;
    linter.rules.nursery.useTailwindSortedClasses = "warn";
  };
in
{
  programs.vii = {
    enable = true;

    options.settings.tabMarker = "›";

    languages = {
      go.enable = true;
      templ.enable = true;
      typescript = {
        enable = true;
        biome = sortClasses;
      };
      svelte = {
        enable = true;
        biome = {
          html.experimentalFullSupportEnabled = true;
          html.formatter = {
            enabled = true;
            indentScriptAndStyle = true;
          };
        };
      };
      web = {
        enable = true;
        biome = sortClasses;
        htmlBiome.html.formatter.enabled = true;
      };
      tailwind.enable = true;
      nix.enable = true;
      lua.enable = true;
      sql.enable = true;
      docker.enable = true;
    };

    git.enable = true;
    pick.enable = true;
    session.enable = true;
    comment.enable = true;
    pairs.enable = true;
    surround.enable = true;
    autoreload.enable = true;

    extras = {
      yankflash.enable = true;
      cursorline.enable = true;
      trailing.enable = true;
      statusline.enable = true;
      readline.enable = true;
      delve.enable = true;
      markdown.enable = true;
      run = {
        enable = true;
        # <Space>t (a shell) is a default.
        settings.commands = {
          "\\" = {
            args = [
              "lf"
              "-selection-path=/dev/stdout"
              "{file}"
            ];
            open = true;
          };
          "<Space>ac" = {
            args = [
              "bwrap-cwd"
              "claude"
            ];
          };
          "<Space>hd" = {
            args = [
              "git"
              "diff"
              "HEAD"
              "--"
              "{file}"
            ];
          };
        };
      };
    };

    keys.normal = {
      "<C-j>" = "window-next";
      "<C-k>" = "window-prev";
      "<C-t>" = "jump-back";
      "grb" = "jump-back";
      "<Space><Space>" = "pick-buffers";
      "<Space>q" = "line-diagnostics";
      "<Space>sd" = "diagnostics";
      "<Space>id" = "toggle-diagnostic-text";
      "<Space>li" = ":lsp-info";
      "<Space>?" = ":keys";
    };

    extraPackages = [ pkgs.lf ];
  };
}
