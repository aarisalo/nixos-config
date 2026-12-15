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
  # lives under ~/carnelian (clone + models), outside the store, per
  # plans/PLAN.md; only this wiring is declarative.
  # --lazy: the API listens at boot but the model loads only on the first
  # request, so VRAM stays free for llama-cpp until Carnelian is actually
  # used. 24 GB cannot hold both models at once: free the card with
  #   curl -X POST 127.0.0.1:8081/unload?wait=1
  # (the next Carnelian request reloads it), or stop llama-cpp first.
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
    };

    Install = {
      WantedBy = [ "default.target" ];
    };
  };
}