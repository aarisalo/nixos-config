{ pkgs, ... }:

{
  environment.systemPackages = [
    pkgs.llama-cpp-vulkan
  ];
  
  services.llama-cpp = {
    enable = true;
    package = pkgs.llama-cpp-vulkan;

    # Takes care of downloading if model not present
    settings.models-preset = (pkgs.formats.ini { }).generate "models.presets.ini" {
      "Qwen3.8-27B" = {
        hf-repo = "unsloth/Qwen3.8-27B-GGUF";
        hf-file = "Qwen3.8-27B-UD-Q4_K_M.gguf";
        ctx-size = "128000";
        cache-type-k = "q8_0";
        cache-type-v = "q5_1";
        temp = "1.0";
        top-p = "0.95";
        top-k = "20";
        min-p = "0.0";
        presence-penalty = "0.0";
        repeat-penalty = "1.0";
        reasoning = "on";
        reasoning-effort = "medium"; 
      };

    };
  };

  systemd.services.llama-cpp = {
    environment = {
      XDG_CACHE_HOME = "/var/cache/llama-cpp";
      MESA_SHADER_CACHE_DIR = "/var/cache/llama-cpp";
    };
  };
}