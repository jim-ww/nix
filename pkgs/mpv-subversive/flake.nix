{
  description = "mpv-subversive with patches";

  inputs.src = {
    url = "git+https://github.com/nairyosangha/mpv-subversive?submodules=1";
    flake = false;
  };

  outputs =
    { src, ... }:
    {
      overlays.default = final: prev: {
        mpvScripts = prev.mpvScripts // {
          mpv-subversive = prev.mpvScripts.buildLua {
            pname = "mpv-subversive";
            version = "0-unstable-${builtins.substring 0 8 (src.lastModifiedDate or "0")}";
            inherit src;
            scriptPath = ".";
            passthru.scriptName = "mpv-subversive";
            patches = [ ./streams.patch ];
            postPatch = ''
              substituteInPlace http/client.lua \
                --replace-fail 'assert(result_code == 0,' 'assert(result_code == 0 or result_code == true,'
              substituteInPlace utils/archive.lua \
                --replace-fail '        return os.execute(cmd)' '        local r, _, code = os.execute(cmd)
                      if type(r) == "number" then return r end
                      return code or 1'
            '';
            runtime-dependencies = with final; [
              curl
              unzip
              unrar
              p7zip
            ];
          };
        };
      };
    };
}
