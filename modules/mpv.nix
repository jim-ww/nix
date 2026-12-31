{ config, ... }:
{
  sops.secrets.jimaku-api-key.owner = config.user;
  sops.templates."mpv-jimaku.conf" = {
    owner = config.user;
    content = "script-opts-append=mpv-subversive-API_TOKEN=${config.sops.placeholder.jimaku-api-key}\n";
  };

  hm =
    {
      pkgs,
      lib,
      inputs,
      ...
    }:
    {
      # in the config dir, so that unwrapped mpv (e.g. the one in ytgo) loads it too
      xdg.configFile."mpv/scripts/mpris.so".source =
        "${pkgs.mpvScripts.mpris}/share/mpv/scripts/mpris.so";

      programs.mpv = {
        enable = true;
        scripts = with pkgs.mpvScripts; [
          mpv-subversive
          mpvacious
          autosubsync-mpv
          inputs.nihongo.packages.${pkgs.stdenv.hostPlatform.system}.mpv-nihongo
        ];
        config = {
          osd-font = lib.mkForce "DejaVu Sans";
          sub-font = lib.mkForce "DejaVu Sans";
          alang = "ja,jpn,jp";
          slang = "ja,jpn,jp";
          include = config.sops.templates."mpv-jimaku.conf".path;
        };
        bindings = {
          "b" = "script-binding find_sub";
          "d" = "script-binding nihongo/lookup";
          "Ctrl+r" = "cycle-values video-rotate 90 180 270 0";
          "Ctrl+R" = "cycle-values video-rotate 270 180 90 0";
        };
      };
    };
}
