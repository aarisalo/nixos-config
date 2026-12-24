{ pkgs, ... }:

{
  systemd.user.services.easyeffects = {
  Unit = {
    Description = "EasyEffects";
    After = [ "pipewire.service" ];
    Requires = [ "pipewire.service" ];
  };

  Service = {
    Type = "simple";

    # Wait 5 seconds before starting EasyEffects
    ExecStartPre = "${pkgs.coreutils}/bin/sleep 2";

    ExecStart = "${pkgs.easyeffects}/bin/easyeffects --service-mode --hide-window";
    ExecStop = "${pkgs.easyeffects}/bin/easyeffects --quit";

    Restart = "on-failure";
  };

  Install = {
    WantedBy = [ "default.target" ];
  };
};

  # Carnelian: Strata engine (gfx1100-tuned fork) behind serve/server.py —
  # OpenAI/Anthropic API on 127.0.0.1:8081 (8080 is llama-cpp). Everything
  # lives under ~/carnelian (clone + models), outside the store; only this
  # wiring is declarative. nixos-rebuild never
  # touches the engine binary, models or venv.
  # --lazy: the API listens at boot but the model loads only on the first
  # request, so VRAM stays free for llama-cpp until Carnelian is actually
  # used. 24 GB cannot hold both models at once: free the card with
  #   curl -X POST -H 'Content-Type: application/json' -d '{}' 'http://127.0.0.1:8081/unload?wait=30'
  # (the next Carnelian request reloads it), or stop llama-cpp first.
  # "idle_unload_s": 1800 in the run config does this automatically after
  # 30 min without requests; the next request reloads the model.
  # Updating after `git pull` in ~/carnelian/Carnelian (full checklist in
  # ~/carnelian/README.md):
  #   ~/carnelian/rebuild-engine.sh       # engine, if engine/ changed
  #   ~/carnelian/rebuild-vision.sh       # CPU picture reader, if tools/vision changed
  #   ~/carnelian/rebuild-vision-hip.sh   # GPU picture reader (strata-vision-hip), same trigger
  #   systemctl --user restart carnelian
  # The run config asks for the GPU picture reader with the CPU one as its
  # fallback (vision.cpu_exe). A re-run of upstream setup.sh rewrites the run
  # config: re-check it.
  # NemoChonk-Nano-95B-A7B Compact (.strata pack) on the ncx runtime
  # (build-nc-hip/strata-nemochonk, rebuilt by ~/carnelian/rebuild-nemochonk.sh
  # when engine/src/nemochonk/ changes) — same serve/server.py pattern as
  # carnelian above, OpenAI API on 127.0.0.1:8082. Packs + DMTP5 drafter +
  # Vision shard live in ~/carnelian/models/nemochonk/ (wired via the
  # nemochonk_dmtp5 / nemochonk_vision / nemochonk_vision_device run-config
  # keys; server.py builds the --dmtp5/--vision flags from them at start).
  # 24 GB VRAM holds one model at a time: before loading this one, free the
  # card from the qwen4 service (or vice versa):
  #   curl -X POST -H 'Content-Type: application/json' -d '{}' 'http://127.0.0.1:8081/unload?wait=30'
  #   curl -X POST -H 'Content-Type: application/json' -d '{}' 'http://127.0.0.1:8082/unload?wait=30'
  # NCX_PAGEABLE_RAM_GIB=4 + MemoryMax=40G + MemorySwapMax=0 keep the 35.5 GiB
  # pack's expert cache inside RAM limits (upstream README run notes).
  systemd.user.services.nemochonk = {
    Unit = {
      Description = "NemoChonk-Nano-95B-A7B Compact (Strata ncx gfx1100) OpenAI-compatible server";
    };

    Service = {
      Type = "simple";
      WorkingDirectory = "/home/akseli/carnelian/Carnelian/terminal";
      ExecStart = "/home/akseli/carnelian/Carnelian/.venv/bin/python serve/server.py --engine strata --config /home/akseli/.dotfiles/home/config/carnelian/carnelian-nemochonk-compact.json --host 127.0.0.1 --port 8082 --lazy";
      Environment = "LD_LIBRARY_PATH=${pkgs.rocmPackages.clr}/lib:${pkgs.rocmPackages.rocm-runtime}/lib:${pkgs.rocmPackages.hipblas}/lib:${pkgs.rocmPackages.hipblaslt}/lib:${pkgs.rocmPackages.rocblas}/lib";
      Restart = "on-failure";
      RestartSec = 15;
      MemorySwapMax = 0;
      MemoryMax = "40G";
    };

    Install = {
      WantedBy = [ "default.target" ];
    };
  };

  # Muse-Glimmer 1.5 30B (GSQ-RCO IQ3_S + unsloth DFlash-2 Q4_K_M drafter +
  # Q8_0 mmproj) on build-glimmer-hip/strata-glimmer (zero-BLAS HIP engine,
  # rebuilt by ~/carnelian/rebuild-glimmer.sh when engine/src/glimmer/ changes)
  # — same serve/server.py pattern as carnelian/nemochonk above, OpenAI API on
  # 127.0.0.1:8083, --lazy (API listens at boot, model loads on first request).
  # 24 GB VRAM holds one model at a time: free the card with
  #   curl -X POST -H 'Content-Type: application/json' -d '{}' 'http://127.0.0.1:8083/unload?wait=30'
  # Benchmark shape: ctx 32768, IQ repack on by default (+2.13 GiB), peak
  # ~17.9 GiB card VRAM + ~1.9 GiB GPU vision; MemoryMax=40G per the README run notes.
  systemd.user.services.glimmer = {
    Unit = {
      Description = "Muse-Glimmer 1.5 30B (Strata glimmer HIP gfx1100) OpenAI-compatible server";
    };

    Service = {
      Type = "simple";
      WorkingDirectory = "/home/akseli/carnelian/Carnelian/terminal";
      ExecStart = "/home/akseli/carnelian/Carnelian/.venv/bin/python serve/server.py --engine strata --config /home/akseli/.dotfiles/home/config/carnelian/carnelian-glimmer-iq3s-df.json --host 127.0.0.1 --port 8083 --lazy";
      # ROCm runtime libs the out-of-store engine needs (zero-BLAS build links
      # only hip::host; the BLAS libs are kept for consistency with the other
      # two services and are harmless).
      Environment = "LD_LIBRARY_PATH=${pkgs.rocmPackages.clr}/lib:${pkgs.rocmPackages.rocm-runtime}/lib:${pkgs.rocmPackages.hipblas}/lib:${pkgs.rocmPackages.hipblaslt}/lib:${pkgs.rocmPackages.rocblas}/lib";
      Restart = "on-failure";
      RestartSec = 15;
      MemorySwapMax = 0;
      MemoryMax = "40G";
    };

    Install = {
      WantedBy = [ "default.target" ];
    };
  };

  systemd.user.services.carnelian = {
    Unit = {
      Description = "Carnelian (Strata gfx1100) OpenAI/Anthropic-compatible server";
    };

    Service = {
      Type = "simple";
      WorkingDirectory = "/home/akseli/carnelian/Carnelian/terminal";
      ExecStart = "/home/akseli/carnelian/Carnelian/.venv/bin/python serve/server.py --engine strata --config /home/akseli/.dotfiles/home/config/carnelian/carnelian-qwen4-iq3s-df2.json --host 127.0.0.1 --port 8081 --lazy";
      # ROCm runtime libs the out-of-store engine needs (built against this
      # nixpkgs' ROCm 7.2; same pkgs via useGlobalPkgs).
      Environment = "LD_LIBRARY_PATH=${pkgs.rocmPackages.clr}/lib:${pkgs.rocmPackages.rocm-runtime}/lib:${pkgs.rocmPackages.hipblas}/lib:${pkgs.rocmPackages.hipblaslt}/lib:${pkgs.rocmPackages.rocblas}/lib";
      Restart = "on-failure";
      RestartSec = 15;
      # The engine's memory is model weights; swapping them costs a stall, and the graphics
      # driver already pauses the GPU when Linux moves memory around. No swap for this cgroup:
      # under global pressure the OOM killer takes the engine instead of stalling the desktop.
      MemorySwapMax = 0;
    };

    Install = {
      WantedBy = [ "default.target" ];
    };
  };
}