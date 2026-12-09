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

      "Qwen4-35B-A3B" = {
        hf-repo = "unsloth/Qwen4-35B-A3B-GGUF";
        hf-file = "UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf";
        ctx-size = "128000";
        cache-type-k = "q8_0";
        cache-type-v = "q8_0";

        # Engram: standalone n-gram table (Q8_0, 21.8 GB, near-lossless:
        # RMSE 0.0053 vs BF16) on the bulkstorage SSD, paged in on demand:
        # zero VRAM, no pinned RAM. With `ple`, the quant's own table shard
        # (shard 2) is not needed. One-time download:
        #   curl -L -o /home/akseli/.llamacpp/Qwen4-35B-A3B-engram-Q8_0.gguf_file \
        #     https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF/resolve/main/engram/Qwen4-35B-A3B-engram-Q8_0.gguf_file
        ple = "/home/akseli/.llamacpp/Qwen4-35B-A3B-engram-Q8_0.gguf_file";
        load-mode = "mmap";
        lazy-mode = "on";
        override-tensor = "per_layer_token_embd=CPU";

        # MTP head ships inside the main shard.
        spec-type = "draft-mtp";
        spec-draft-n-max = "2";

        flash-attn = "on";
        parallel = "1";
        fit = "off"; # fail loudly rather than OOM the desktop
        mmproj-offload = "false"; # vision encoder weights in system RAM, not VRAM

        # Qwen4 card, thinking mode
        temp = "1.0";
        top-p = "0.95";
        top-k = "20";
        min-p = "0.0";
        presence-penalty = "0.0";
        repeat-penalty = "1.0";
        reasoning = "on";
        reasoning-effort = "high"; # Qwen4 template only accepts xhigh/high/low/off
      };

    };
  };

  systemd.services.llama-cpp = {
    # The service runs with ProtectHome; expose only the engram dir read-only.
    serviceConfig.ReadOnlyPaths = [ "/home/akseli/.llamacpp" ];
    environment = {
      XDG_CACHE_HOME = "/var/cache/llama-cpp";
      MESA_SHADER_CACHE_DIR = "/var/cache/llama-cpp";
    };
  };
}