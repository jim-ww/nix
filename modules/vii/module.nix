{ vii, ... }:
{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.vii;

  tools =
    with pkgs;
    [
      wl-clipboard
      ripgrep
      git
      gopls
      nil
      sqls
      typescript-language-server
      vscode-langservers-extracted
      svelte-language-server
      tailwindcss-language-server
      dockerfile-language-server
      docker-compose-language-service
      templ
      nixfmt
      stylua
      lua-language-server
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

  # The config program: ./config/main.go built against the vii checkout.
  # proxyVendor keeps vii itself out of the fixed-output module download,
  # so vendorHash only changes when external dependencies do.
  viiConfig = pkgs.buildGoModule {
    pname = "vii";
    version = "0-unstable";
    src = ./config;
    postPatch = ''
      cp -r ${vii} vii
      chmod -R u+w vii
    '';
    proxyVendor = true;
    vendorHash = "sha256-SkrV+LXlABcRUunGezA7EhPRGAoVCk2FkUliuWmHRzs=";
    subPackages = [ "." ];
    ldflags = [
      "-s"
      "-w"
    ];
    meta.mainProgram = "viiconfig";
  };

  viiWrapped =
    pkgs.runCommand "vii-wrapped"
      {
        nativeBuildInputs = [ pkgs.makeWrapper ];
        meta.mainProgram = "vii";
      }
      ''
        mkdir -p $out/bin
        makeWrapper ${viiConfig}/bin/viiconfig $out/bin/vii \
          --suffix PATH : ${lib.makeBinPath tools} \
          --set VII_BIOME_SORT ${biomeSortClasses} \
          --set VII_BIOME_HTML ${biomeHtml} \
          --set VII_BIOME_SVELTE ${biomeSvelte} \
          ${lib.optionalString cfg.python.enable "--set VII_PYTHON 1"}
      '';
in
{
  options.vii.python.enable = lib.mkEnableOption "Python support (basedpyright, ruff) in vii";

  config.home.packages = [ viiWrapped ];
}
