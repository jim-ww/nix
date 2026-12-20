{
  programs.codex = {
    enable = true;
    #context = "";
    settings = {
      model = "k3.1-pro";
      model_provider = "kimi";
      web_search = "live";
      tui.screen_reader_detection_done = true;
      model_providers = {
        # kimi = {
        # name = "Kimi";
        # base_url = "https://api.kimi.ai/coding/v1";
        # env_key = "KIMI_API_KEY";
        # wire_api = "responses";
        # };
        #ollama = {
        #  name = "Ollama";
        #  baseURL = "http://localhost:11434/v1";
        #  envKey = "OLLAMA_API_KEY";
        #};
      };
    };
  };
}
