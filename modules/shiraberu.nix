{
  services.shiraberu = {
    enable = true;
    providers = {
      videos = [ "all" ];
      images = [ "all" ];
      default = [
        "ddg"
        #"all"
        #"-brave"
        #"-reddit"
        #"-startpage"
        #"-yahoo"
      ];
    };
    timeout = "15s";
  };
}
