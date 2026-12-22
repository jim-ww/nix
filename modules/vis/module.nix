{
  vis-lspc,
  vis-pairs,
  vis-surround,
  vis-commentary,
  ...
}:
{
  pkgs,
  lib,
  config,
  ...
}:
let
  c = config.lib.stylix.colors.withHashtag;
  cfg = config.vis;

  tools =
    with pkgs;
    [
      wl-clipboard
      fzf
      ripgrep
      diffutils
      gopls
      delve
      nil
      sqls
      typescript-language-server
      vscode-langservers-extracted
      svelte-language-server
      tailwindcss-language-server
      dockerfile-language-server
      docker-compose-language-service
      gofumpt
      templ
      nixfmt
      stylua
      biome
      golangci-lint
    ]
    ++ lib.optionals cfg.python.enable [
      ruff
      basedpyright
    ];

  biomeSortClasses = pkgs.writeTextDir "biome.jsonc" (
    builtins.toJSON {
      html.experimentalFullSupportEnabled = true;
      linter.rules.nursery.useTailwindSortedClasses = "warn";
    }
  );

  biomeHtml = pkgs.writeTextDir "biome.jsonc" (builtins.toJSON { html.formatter.enabled = true; });

  biomeSvelte = pkgs.writeTextDir "biome.jsonc" (
    builtins.toJSON {
      html.experimentalFullSupportEnabled = true;
      html.formatter = {
        enabled = true;
        indentScriptAndStyle = true;
      };
    }
  );

  lspc = pkgs.applyPatches {
    name = "vis-lspc";
    src = vis-lspc;
    patches = [
      ./lspc-config-null.patch
      ./lspc-api.patch
      ./lspc-lifecycle.patch
      ./lspc-parser.patch
    ];
  };

  commentary = pkgs.applyPatches {
    name = "vis-commentary";
    src = vis-commentary;
    patches = [ ./vis-commentary-nix.patch ];
  };

  visPkg = pkgs.vis.overrideAttrs (old: {
    makeFlags = (old.makeFlags or [ ]) ++ [ "API=3247" ];
    configureFlags = (old.configureFlags or [ ]) ++ [ "--disable-curses" ];
    patches = (old.patches or [ ]) ++ [
      ./vis-process-pool.patch
      ./vis-line-draw.patch
      ./vis-hangup.patch
      ./vis-utf8-eof.patch
    ];
  });

  vis =
    pkgs.runCommand "vis-wrapped"
      {
        nativeBuildInputs = [ pkgs.makeWrapper ];
        meta.mainProgram = "vis";
      }
      ''
        mkdir -p $out/bin
        for b in ${visPkg}/bin/*; do
          makeWrapper $b $out/bin/$(basename $b) --suffix PATH : ${lib.makeBinPath tools} \
            --set VIS_BIOME_SORT ${biomeSortClasses} \
            --set VIS_BIOME_HTML ${biomeHtml} \
            --set VIS_BIOME_SVELTE ${biomeSvelte} \
            --set VIS_CJSON ${cjson}/lib/lua/5.5/cjson.so
        done
      '';

  cjson = pkgs.lua55Packages.lua-cjson;

  colors = lib.filterAttrs (n: _: builtins.match "base0[0-9A-F]" n != null) c;
in
{
  options.vis.python.enable = lib.mkEnableOption "Python support (basedpyright, ruff) in vis";

  config = {
    home.packages = [ vis ];

    xdg.configFile = {
      "vis/visrc.lua".source = ./visrc.lua;
      "vis/pick.lua".source = ./pick.lua;
      "vis/lsp.lua".source = ./lsp.lua;
      "vis/fmt.lua".source = ./fmt.lua;
      "vis/git.lua".source = ./git.lua;
      "vis/menu.lua".source = ./menu.lua;
      "vis/diag.lua".source = ./diag.lua;
      "vis/lint.lua".source = ./lint.lua;
      "vis/complete.lua".source = ./complete.lua;
      "vis/hints.lua".source = ./hints.lua;
      "vis/ux.lua".source = ./ux.lua;
      "vis/status.lua".source = ./status.lua;
      "vis/delve.lua".source = ./delve.lua;
      "vis/md.lua".source = ./md.lua;
      "vis/session.lua".source = ./session.lua;
      "vis/templ.lua".source = ./templ.lua;
      "vis/plugins/vis-lspc".source = lspc;
      "vis/lexers".source = ./lexers;
      "vis/vis-pairs".source = vis-pairs;
      "vis/vis-surround".source = vis-surround;
      "vis/vis-commentary".source = commentary;
      "vis/themes/stylix.lua".source = ./themes/stylix.lua;
      "vis/colors.lua".text = "return ${lib.generators.toLua { } colors}";
    }
    // lib.optionalAttrs cfg.python.enable {
      "vis/python.lua".source = ./python.lua;
    };
  };
}
