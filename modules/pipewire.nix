{
  services.pipewire = {
    enable = true;
    pulse.enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;

    # Playback-only socket for bwrap sandboxes.
    extraConfig.pipewire-pulse."99-sandbox" = {
      "pulse.properties" = {
        "server.address" = [
          "unix:native"
          {
            address = "unix:sandbox";
            "client.access" = "restricted";
          }
        ];
        # Modules can write files and open ports outside the sandbox. This can
        # only be turned off for all clients.
        "pulse.allow-module-loading" = false;
      };
      "pulse.rules" = [
        {
          matches = [ { "pipewire.client.access" = "restricted"; } ];
          actions.quirks = [
            "block-record-stream"
            "block-source-volume"
            "block-sink-volume"
          ];
        }
      ];
    };
  };
}
