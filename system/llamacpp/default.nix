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
      # GSQ-RCO (ISTA-DASLab) 3.25 bpw non-uniform quant: 15.54 GB file, 14.03 GB
      # on GPU, 100.2% of the base model's task average (IQ3_S within noise).
      "Qwen4-35B-A3B-GSQ" = {
        hf-repo = "ISTA-DASLab/Qwen4-35B-A3B-GSQ-RCO-GGUF";
        hf-file = "Qwen4-35B-A3B-GSQ-RCO-IQ3_XXS-00001-of-00002.gguf";
        # 256k. Only the 10 full_attention layers of the 40 keep KV; the 30 DeltaNet
        # layers hold recurrent state instead. f16 K+V = 20 KiB/token (2 kv heads x
        # 256 head_dim), ~5.2 GB at 256k -- fits with ~1.5 GB spare. Exact K/V avoids
        # quantization error at the long tail; fallback if it won't come up:
        # cache-type-v = "q8_0" or ctx 128000.
        ctx-size = "262144";
        cache-type-k = "f16";
        cache-type-v = "f16";

        # ple = ISTA's BF16 n-gram table (40.96 GB), NOT the Q8_0 one (21.76 GB):
        # the RCO search and the card's 100.2% both assume BF16, and Q8_0 is
        # unbenchmarked. The table is mmap'd from SSD, one row read per token ->
        # zero VRAM; on this 30 GiB-RAM box that's NVMe I/O, not OOM risk. Keep
        # the Q8_0 file cached until an A/B says BF16 is worth it. One-time
        # download (as root, so the dynamic-user sandbox can read it):
        #   sudo curl -L -o /var/cache/llama-cpp/Qwen4-35B-A3B-ngram-BF16.gguf \
        #     https://huggingface.co/ISTA-DASLab/Qwen4-35B-A3B-GSQ-RCO-GGUF/resolve/main/ngram/Qwen4-35B-A3B-ngram-BF16.gguf
        ple = "/var/cache/llama-cpp/Qwen4-35B-A3B-ngram-BF16.gguf";
        load-mode = "mmap";
        lazy-mode = "on";
        override-tensor = "per_layer_token_embd=CPU";

        # MTP head ships inside the main shard (Dec 7 weights). n_max = sequential
        # MTP passes per verify step (default 3, as in ISTA's examples). Qwen4's one
        # nextn layer means the multi-head clamp never fires; 4+ only costs compute
        # (one RADV report crashes at 4).
        spec-type = "draft-mtp";
        spec-draft-n-max = "3";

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

      # Swift-Qwen4-35B-A3B (UkisAI): reasoning-efficient derivative, identical
      # ISTA GSQ-RCO allocations, same flags as above. Reuses the cached base-model
      # BF16 ple table; Swift's own ngram/ copy is not needed.
      "Swift-Qwen4-35B-A3B-GSQ" = {
        hf-repo = "ukisai/Swift-Qwen4-35B-A3B-GSQ-RCO-GGUF";
        hf-file = "Swift-Qwen4-35B-A3B-GSQ-RCO-IQ3_XXS-00001-of-00002.gguf";
        ctx-size = "262144";
        cache-type-k = "f16";
        cache-type-v = "f16";

        ple = "/var/cache/llama-cpp/Qwen4-35B-A3B-ngram-BF16.gguf";
        load-mode = "mmap";
        lazy-mode = "on";
        override-tensor = "per_layer_token_embd=CPU";

        spec-type = "draft-mtp";
        spec-draft-n-max = "3";

        flash-attn = "on";
        parallel = "1";
        fit = "off"; # fail loudly rather than OOM the desktop
        mmproj-offload = "false";

        temp = "1.0";
        top-p = "0.95";
        top-k = "20";
        min-p = "0.0";
        presence-penalty = "0.0";
        repeat-penalty = "1.0";
        reasoning = "on";
        reasoning-effort = "xhigh";
      };

    };
  };

  systemd.services.llama-cpp = {
    environment = {
      XDG_CACHE_HOME = "/var/cache/llama-cpp";
      MESA_SHADER_CACHE_DIR = "/var/cache/llama-cpp";
    };
    serviceConfig = {
      # Same reasoning as the carnelian/strata service (home/userservices):
      # model weights swapping in/out costs stalls, and the driver pauses the
      # GPU when the kernel moves memory around. No swap for this cgroup:
      # under global pressure the OOM killer takes llama-cpp instead of
      # stalling the desktop; a restart reloads the model.
      MemorySwapMax = 0;
    };
  };
}