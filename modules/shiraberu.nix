{
  services.shiraberu = {
    enable = true;
    providers = {
      videos = [ "all" ];
      images = [
        "all"
        "-9gag" # unrelated results
        "-lemmy" # unrelated results
        "-gab" # unrelated results
      ];
      default = [
        # "all"
        "ddg"
        #"-brave"
        #"-reddit"
        #"-startpage"
        #"-yahoo"
      ];
    };
    timeout = "10s";
    safeSearch = "off";
  };
}
