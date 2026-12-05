{
  services.shiraberu = {
    enable = true;
    providers.default = [
      "all"
      "-brave"
      "-reddit"
      "-startpage"
      "-yahoo"
    ];
    timeout = "15s";
  };
}
