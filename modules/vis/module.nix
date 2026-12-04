{ vis-lspc }:
{
  pkgs,
  lib,
  config,
  ...
}:
let
  c = config.lib.stylix.colors.withHashtag;

  tools = with pkgs; [
    wl-clipboard
    fzf
    ripgrep
    gopls
    nil
    sqls
    typescript-language-server
    vscode-langservers-extracted
  ];

  visPkg = pkgs.vis.overrideAttrs (old: {
    makeFlags = (old.makeFlags or [ ]) ++ [ "API=3247" ];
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
          makeWrapper $b $out/bin/$(basename $b) --suffix PATH : ${lib.makeBinPath tools}
        done
      '';

  colors = lib.filterAttrs (n: _: builtins.match "base0[0-9A-F]" n != null) c;
in
{
  home.packages = [ vis ];

  xdg.configFile = {
    "vis/visrc.lua".source = ./visrc.lua;
    "vis/pick.lua".source = ./pick.lua;
    "vis/lsp.lua".source = ./lsp.lua;
    "vis/plugins/vis-lspc".source = vis-lspc;
    "vis/themes/stylix.lua".source = ./themes/stylix.lua;
    "vis/colors.lua".text = "return ${lib.generators.toLua { } colors}";
  };
}
