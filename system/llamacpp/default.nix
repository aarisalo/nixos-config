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
      # GSQ-RCO (ISTA-DASLab) 3.25 bpw non-uniform quant of the same base model.
      # Card figures: 15.54 GB file, 14.03 GB on GPU, vs UD-IQ4_XS at ~20.5 GB of
      # weights -- ~6.5 GB less VRAM, and the card reports 100.2% of the base
      # model's task average (its 3.5 bpw IQ3_S build is within noise of it).
      # Same parameters as above.
      "Qwen4-35B-A3B-GSQ" = {
        hf-repo = "ISTA-DASLab/Qwen4-35B-A3B-GSQ-RCO-GGUF";
        hf-file = "Qwen4-35B-A3B-GSQ-RCO-IQ3_XXS-00001-of-00002.gguf";
        # 256k. Only the 10 full_attention layers of the 40 keep a KV cache; the 30
        # Gated DeltaNet layers hold per-slot recurrent state instead. f16 K+V at
        # 2 kv heads x 256 head_dim is 20 KiB/token, so ~5.2 GB at 256k. f16 over
        # q8_0 (~2.8 GB) is a +2.5 GB delta that fits in the ~4 GB of VRAM free
        # with the cache resident, leaving ~1.5 GB spare -- exact K/V removes any
        # quantization error at the 256k tail, where q4-class K caches fail
        # retrieval silently and q8_0 divergence grows with context. If it won't
        # come up, fall back to cache-type-v = "q8_0" (delta +1.2 GB) or ctx 128000.
        ctx-size = "262144";
        cache-type-k = "f16";
        cache-type-v = "f16";

        # N-gram table via --ple: ISTA's own BF16 table (40.96 GB), NOT the
        # unsloth Q8_0 one used by the entry above. Reasons, from the repo card
        # and discussion #14:
        #   1. The RCO search that picked this build's 161 per-tensor types ran
        #      against a BF16 table; ISTA: "had we chosen Q8 instead of BF16, the
        #      models we released would have been different."
        #   2. The card's 100.2% recovery was measured with BF16; they state
        #      plainly that they have not benchmarked the Q8_0 table, and treat
        #      anything below it as disk-space-only compromise.
        #   3. Table is mmap'd from SSD, one row read per token, never a matmul
        #      operand -> zero VRAM. /var has ~651 GB free, so 41 GB is cheap.
        #      On this 30 GiB-RAM box the table cannot be resident, so lookups
        #      become random NVMe reads; mmap'd pages are reclaimable, so this is
        #      I/O cost, not OOM risk. One report in that thread has BF16 ~30%
        #      faster than Q8_0 (no dequant step), which is not yet confirmed here.
        # Keep the Q8_0 file until an A/B says BF16 is worth it. One-time download
        # (as root, so the dynamic-user sandbox can read it):
        #   sudo curl -L -o /var/cache/llama-cpp/Qwen4-35B-A3B-ngram-BF16.gguf \
        #     https://huggingface.co/ISTA-DASLab/Qwen4-35B-A3B-GSQ-RCO-GGUF/resolve/main/ngram/Qwen4-35B-A3B-ngram-BF16.gguf
        ple = "/var/cache/llama-cpp/Qwen4-35B-A3B-ngram-BF16.gguf";
        load-mode = "mmap";
        lazy-mode = "on";
        override-tensor = "per_layer_token_embd=CPU";

        # MTP head ships inside the main shard (updated Dec 7 weights).
        # n_max = sequential MTP head passes per verify step (llama.cpp default 3,
        # and ISTA's examples use 3). Not clamped here: Qwen4 has one nextn layer,
        # so the multi-head clamp in common/speculative.cpp never fires. 4+ is
        # accepted and just costs compute -- one RADV report has it crashing at 4.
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

      # Swift-Qwen4-35B-A3B (UkisAI): reasoning-efficient derivative of the same
      # base model, quantized with the identical ISTA GSQ-RCO per-tensor
      # allocations. Same IQ3_XXS tier, same flags as above. The ple table is
      # the same base-model BF16 n-gram file already cached from the ISTA repo;
      # Swift ships its own copy under ngram/ but it is not needed separately.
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
  };
}