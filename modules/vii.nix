/*
  ## Keys
  | Key | Action |
  |---|---|
  | `\` | lf, opening the chosen file |
  | `␣t` / `␣ac` / `␣hd` | `$SHELL` / claude / `git diff HEAD` of the file |
  | `␣sf` `␣sg` `␣sw` `␣/` `␣sr` | files / grep / word / lines / recent files |
  | `␣␣` | buffers |
  | `␣?` | all bindings; Enter runs one |
  | `<C-q>` in a picker / `]q` `[q` / `:copen` | send its places to the quickfix list / step through it / list it |
  | `:cdo s/old/new/g` then `:wa` | replace across every quickfix place (grep → `<C-q>` → `:cdo`) |
  | `gf` | open the file under the cursor (at `:line:col`) |
  | `<C-j>` / `<C-k>` | next / previous window |
  | `:tabnew` / `gt` `gT` | tab pages |
  | `!motion` / `:%!cmd` / `:!cmd` | filter text through a shell command / run one |
  | `<C-o>` / `<C-t>` / `grb` | jump back |
  | `gd gD grr gri grt gO K grn gra` | language server navigation, hover, rename, code actions |
  | `␣ss` | search the project's symbols (gopls) |
  | `]d [d` / `␣q` / `␣sd` / `␣id` | diagnostics: next, previous / line / list / toggle text |
  | `]c [c` / `␣hp` `␣hr` `␣hb` | git hunks / preview, reset, blame |
  | `␣f` / `␣ih` / `␣li` | format / inlay hints / server info |
  | `gc` / `ds` `cs` `S` | comments / surround |
  | `␣b` / `␣B` / `F5` | breakpoint / conditional breakpoint / debug with delve |
  | `␣gt` / `␣gT` | go test at the cursor / all tests |
  | `␣m` | toggle markdown rendering |
  | insert `<C-s>` | signature help (also after `(` and `,`) |
  | insert `M-b` `M-f` `M-BS` | word back, forward, delete |
*/
{ pkgs, ... }:
let
  # Fallback biome config for projects without their own: tailwind class
  # sorting and full HTML support.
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
      python.enable = true;
      sql.enable = true;
      docker.enable = true;
    };

    git.enable = true;
    pick = {
      enable = true;
      settings.keys.buffers = "<Space><Space>";
    };
    session.enable = true;
    comment.enable = true;
    pairs.enable = true;
    surround.enable = true;
    autoreload.enable = true;
    editorconfig.enable = true;
    undofile.enable = true;
    fold = {
      enable = true;
      settings = {
        method = "treesitter";
        level = 99;
      };
    };
    keywordprg.enable = true;
    gotofile.enable = true;
    increment.enable = true;
    lineundo.enable = true;

    extras = {
      yankflash.enable = true;
      cursorline.enable = true;
      trailing.enable = true;
      statusline.enable = true;
      readline.enable = true;
      delve.enable = true;
      markdown.enable = true;
      filter.enable = true;
      tabs.enable = true;
      wordcomplete.enable = true;
      pathcomplete.enable = true;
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
      "<Space>q" = "line-diagnostics";
      "<Space>sd" = "diagnostics";
      "<Space>id" = "toggle-diagnostic-text";
      "<Space>li" = ":lsp-info";
      "<Space>?" = ":keys";
    };

    extraPackages = [ pkgs.lf ];
  };
}
