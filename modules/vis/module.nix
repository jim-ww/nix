{ }:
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
  ];

  vis =
    pkgs.runCommand "vis-wrapped"
      {
        nativeBuildInputs = [ pkgs.makeWrapper ];
        meta.mainProgram = "vis";
      }
      ''
        mkdir -p $out/bin
        for b in ${pkgs.vis}/bin/*; do
          makeWrapper $b $out/bin/$(basename $b) --suffix PATH : ${lib.makeBinPath tools}
        done
      '';

  theme = ''
    require('themes/base-16')
    local lexers = vis.lexers
    local function fg(v) return 'fore:' .. v end
    local function bg(v) return 'back:' .. v end

    lexers.STYLE_DEFAULT = fg('${c.base05}') .. ',' .. bg('${c.base00}')
    lexers.STYLE_NOTHING = bg('${c.base00}')
    lexers.STYLE_IDENTIFIER = fg('${c.base05}')
    lexers.STYLE_COMMENT = fg('${c.base03}')
    lexers.STYLE_KEYWORD = fg('${c.base0E}')
    lexers.STYLE_STRING = fg('${c.base0B}')
    lexers.STYLE_NUMBER = fg('${c.base09}')
    lexers.STYLE_CONSTANT = fg('${c.base09}')
    lexers.STYLE_FUNCTION = fg('${c.base0D}')
    lexers.STYLE_DEFINITION = fg('${c.base0D}')
    lexers.STYLE_TYPE = fg('${c.base0A}')
    lexers.STYLE_CLASS = fg('${c.base0A}')
    lexers.STYLE_LABEL = fg('${c.base0A}')
    lexers.STYLE_OPERATOR = fg('${c.base0C}')
    lexers.STYLE_REGEX = fg('${c.base0C}')
    lexers.STYLE_VARIABLE = fg('${c.base08}')
    lexers.STYLE_TAG = fg('${c.base08}')
    lexers.STYLE_ATTRIBUTE = fg('${c.base09}')
    lexers.STYLE_PREPROCESSOR = fg('${c.base0F}')
    lexers.STYLE_EMBEDDED = fg('${c.base0F}')
    lexers.STYLE_ERROR = fg('${c.base08}') .. ',italics'
    lexers.STYLE_WHITESPACE = fg('${c.base02}')
    lexers.STYLE_HEADING = fg('${c.base0D}') .. ',bold'
    for i = 1, 6 do lexers['STYLE_HEADING_H' .. i] = lexers.STYLE_HEADING end
    lexers.STYLE_LIST = fg('${c.base0E}')
    lexers.STYLE_LINK = fg('${c.base0C}') .. ',underlined'
    lexers.STYLE_REFERENCE = fg('${c.base0C}')
    lexers.STYLE_CODE = fg('${c.base0B}')
    lexers.STYLE_ADDITION = fg('${c.base0B}')
    lexers.STYLE_DELETION = fg('${c.base08}')
    lexers.STYLE_CHANGE = fg('${c.base0A}')

    lexers.STYLE_LINENUMBER = fg('${c.base03}') .. ',' .. bg('${c.base00}')
    lexers.STYLE_LINENUMBER_CURSOR = fg('${c.base0A}') .. ',' .. bg('${c.base01}')
    lexers.STYLE_CURSOR = 'reverse'
    lexers.STYLE_CURSOR_PRIMARY = fg('${c.base00}') .. ',' .. bg('${c.base05}')
    lexers.STYLE_CURSOR_LINE = bg('${c.base01}') .. ',keep_attribute'
    lexers.STYLE_COLOR_COLUMN = bg('${c.base01}')
    lexers.STYLE_SELECTION = bg('${c.base02}') .. ',keep_attribute'
    lexers.STYLE_STATUS = fg('${c.base04}') .. ',' .. bg('${c.base01}')
    lexers.STYLE_STATUS_FOCUSED = fg('${c.base05}') .. ',' .. bg('${c.base02}') .. ',bold'
    lexers.STYLE_SEPARATOR = fg('${c.base02}') .. ',' .. bg('${c.base00}')
    lexers.STYLE_INFO = fg('${c.base0A}') .. ',bold'
    lexers.STYLE_EOF = fg('${c.base02}')
  '';
in
{
  home.packages = [ vis ];

  xdg.configFile = {
    "vis/visrc.lua".source = ./visrc.lua;
    "vis/pick.lua".source = ./pick.lua;
    "vis/themes/stylix.lua".text = theme;
  };
}
