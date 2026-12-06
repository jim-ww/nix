{ pkgs, lib, ... }: {
  stylix.enable = true;
  stylix.targets.qt.enable = false;
  stylix.base16Scheme = "${pkgs.base16-schemes}/share/themes/tokyo-night-terminal-dark.yaml"; # -dark / -terminal-dark
  stylix.polarity = "dark";
  stylix.targets.grub.enable = false;
  stylix.cursor = {
    name = "Bibata-Modern-Classic";
    package = pkgs.bibata-cursors.overrideAttrs (_: {
      buildPhase = ''
        runHook preBuild
        ctgen configs/normal/x.build.toml -p x11 -d $bitmaps/Bibata-Modern-Classic -n 'Bibata-Modern-Classic' -c 'Black and rounded edge Bibata XCursors'
        runHook postBuild
      '';
    });
    size = 20;
  };
  stylix.opacity =
    let
      opacity = 0.95;
    in
    {
      applications = opacity;
      desktop = opacity;
      popups = opacity;
      terminal = opacity;
    };
  stylix.fonts = {
    # monospace = {
    #   name = "JetBrains Mono";
    #   package = pkgs.jetbrains-mono;
    # };
    monospace = {
      name = "Cozette";
      package = pkgs.cozette;
    };
    sansSerif = {
      # name = "DejaVu Sans";
      # package = pkgs.dejavu_fonts;
      name = "Cozette";
      package = pkgs.cozette;
    };
    serif = {
      name = "Cozette";
      package = pkgs.cozette;
      # name = "DejaVu Serif";
      # package = pkgs.dejavu_fonts;
    };
    emoji = {
      package = pkgs.noto-fonts-monochrome-emoji;
      name = "Noto Emoji";
    };
    sizes = {
      applications = 18; # 16
      desktop = 19; # 16; # 18; # 12;
      popups = 15; # 12;
      terminal = 13; # 8; # 10;
    };
  };

  fonts.packages = with pkgs; [
    dejavu_fonts
    ipaexfont
  ];
  fonts.fontconfig.defaultFonts = {
    monospace = lib.mkAfter [
      "DejaVu Sans Mono"
      "IPAexGothic"
    ];
    sansSerif = lib.mkAfter [
      "DejaVu Sans"
      "IPAexGothic"
    ];
    serif = lib.mkAfter [
      "DejaVu Serif"
      "IPAexMincho"
    ];
  };

  stylix.icons = {
    enable = false;
    package = pkgs.paper-icon-theme;
    dark = "Paper";
    light = "Paper";
  };

  stylix.targets.kmscon.enable = false;
}
