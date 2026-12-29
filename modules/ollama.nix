{
  pkgs,
  lib,
  inputs,
  ...
}:
let
  # unstable ollama-vulkan is often not in the binary cache yet
  ollama = inputs.nixpkgs-stable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.ollama-vulkan;
in
{
  # impermanence directory mount fix
  systemd.services.ollama.serviceConfig = {
    DynamicUser = lib.mkForce false;
    StateDirectory = lib.mkForce null;
  };
  systemd.services.ollama-model-loader = {
    startLimitIntervalSec = 0;
    # oneshot so postStart runs after pull/sync finished (sync would delete inkling2)
    serviceConfig.Type = lib.mkForce "oneshot";
    # ollama.service Type=exec returns before the HTTP server is listening
    preStart = ''
      until ${lib.getExe ollama} list >/dev/null 2>&1; do
        sleep 1
      done
    '';
    # gguf-derived stops include <|message_model|>/<|end_message|>, which end generation
    # before/after the thinking block -> empty reply. Create a variant with sane stops.
    postStart = ''
      ${lib.getExe ollama} create inkling2 -f ${pkgs.writeText "Modelfile" ''
        FROM hf.co/AtomicChat/Inkling-2-Mini-Uncensored-GGUF:AD-IQ3_XXS
        PARAMETER stop <|message_user|>
        PARAMETER stop <|message_system|>
        PARAMETER stop <|content_model_end_sampling|>
      ''}
    '';
  };
  services.ollama = {
    enable = true;
    package = ollama;
    syncModels = true; # remove models not specified below
    loadModels = [
      "hf.co/bartowski/L3-8B-Stheno-v3.2-GGUF:Q4_K_M" # RP, load 15.2-15.4s | prefill 38.1 t/s | gen 5.42 t/s
      "hf.co/AtomicChat/Inkling-2-Mini-Uncensored-GGUF:AD-IQ3_XXS" # coding/agentic, thinking
      # "mannix/llama3.1-8b-abliterated" # general purpose, no thinking
      # "fredrezones55/Qwen3.6-35B-A3B-Uncensored-HauhauCS-Aggressive:IQ2_M" # thinking, latest data cutoff
    ];
    environmentVariables = {
      OLLAMA_NUM_THREADS = "8";
      OLLAMA_VULKAN = "1";
      OLLAMA_IGPU_ENABLE = "1";
      OLLAMA_NO_CLOUD = "1";
      # OLLAMA_CLOUD_BASE_URL = "http://localhost:9080";
    };
  };
}
