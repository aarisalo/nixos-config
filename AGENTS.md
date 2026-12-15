## Agent skills

### Domain docs

Single-context: `GLOSSARY.md` and `docs/adr/` at the repo root. See `docs/agents/domain.md`.

## Repo layout

NixOS flake + home-manager. One machine (`nixpc`), one user (`akseli`).

Placement rules for new modules:

- NixOS system options/packages (system profile, may be privileged) → `system/`
- home-manager options for `akseli` (user packages, user services) → `home/`
- Declarative program config files → `home/config/`, wired in by the program's home module
- Configuration that applies to every machine → `core/`
- Machine-specific configuration → `hosts/<name>/`

A program may legitimately have a module in both `system/` and `home/` (see `niri`).
Terminology in `GLOSSARY.md`. Details in `docs/agents/nix.md`.

## Git and NixOS rebuild

Run yourself:

- Git inspection (`status`, `diff`, `log`, `show`, `blame`, `rev-parse`) and local recording (`add`, `commit`).
- `nixos-rebuild build` and `nixos-rebuild test` — `test` needs sudo; it applies to the running session only and reverts on reboot. If sudo asks for a password, hand me the command instead.

Hand me the command, ready to run, for everything else that changes state:
`push`, `pull`, `stash`, `reset`, `rebase`, branch and remote changes; `nixos-rebuild switch`/`boot` and `nix flake update`.

## Verifying config changes

After editing the configuration, run these and report which passed:

1. `nix eval --raw .#nixosConfigurations.nixpc.config.system.build.toplevel.drvPath` — syntax, renamed or unknown options, broken imports.
2. `nixos-rebuild build --flake .#nixpc` — closure builds; writes `./result` in the repo root.
3. `nixos-rebuild dry-activate --flake .#nixpc` — which units activation would touch (the list is incomplete by design).

These three never run the activation script, so activation-time breakage stays invisible to them. When activation matters and no root is available, `nixos-rebuild build-vm` boots the config in QEMU (`/dev/kvm` is world-accessible) — slow, so reach for it deliberately.

## MCP servers

MCP-NixOS exposes two (yes, two) MCP tools to your AI assistant:

    nix — one unified query tool for search, info, stats, option browsing, channels, flake inputs, and binary cache lookups across every source below.
    nix_versions — package version history with nixpkgs commit hashes via NixHub.io.