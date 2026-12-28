# AGENTS.md

## Overview

NixOS flake for two hosts:

- `sashi-main` — desktop, NVIDIA, gaming (Steam/AAGL), libvirt/QEMU
- `sashi-letsnote` — laptop, no NVIDIA/gaming; `hosts/sashi-letsnote/hardware-configuration.nix` is a CI placeholder (not real hardware values)

Shared system modules live in `system/`; host-specific imports in `hosts/<host>/default.nix`.
Home-manager config is `sashi/core` (shared) + `sashi/gaming` (sashi-main only), imported per host.
Generic Noctalia/Umbriel settings live in `sashi/lib/*-base.nix`; host monitor/bar/wallpaper overrides in `hosts/<host>/{umbriel,noctalia}.nix`.
`README.md` (Japanese) documents module contents and setup; `docs/secureboot.md` is authoritative for Lanzaboote/Secure Boot.

## Commands

**Always rebuild from the remote source** (`github:sashisashi569/dotfile-nixos`), never from the local working tree:

```bash
sudo nixos-rebuild boot --refresh --accept-flake-config \
  --flake github:sashisashi569/dotfile-nixos#sashi-main

# sashi-letsnote
sudo nixos-rebuild boot --refresh --accept-flake-config \
  --flake github:sashisashi569/dotfile-nixos#sashi-letsnote
```

Use `boot` unless the user explicitly asks for `switch`. `rebuild.sh` is a local-checkout convenience wrapper only; do not use it for system rebuilds under this rule. (It maps legacy hostname `sashi-mainpc` to `sashi-main` and honors `NIXOS_HOST`.)

Fast evaluation and CI-equivalent build (always verify both hosts for shared changes; there is no test suite or lint step):

```bash
nix eval --raw .#nixosConfigurations.sashi-main.config.system.build.toplevel.drvPath
nix eval --raw .#nixosConfigurations.sashi-letsnote.config.system.build.toplevel.drvPath

nix build --accept-flake-config --no-link --keep-going \
  .#nixosConfigurations.sashi-main.config.system.build.toplevel \
  .#nixosConfigurations.sashi-letsnote.config.system.build.toplevel

nix fmt   # nixfmt via flake formatter
```

`--accept-flake-config` is required to use the chaotic-nyx and aagl binary caches declared in `flake.nix`; without it the kernel/launchers may be built from source.

## Repo-specific constraints

- **Remote flake is the source of truth.** Weekly CI (`.github/workflows/update-flake.yml`, Sun 12:00 UTC) runs `nix flake update`, builds both hosts, and commits `flake.lock` (with `nix store diff-closures` in the message) only if both succeed. Local timers in `system/core/auto-upgrade.nix` run `nixos-rebuild boot --refresh` Monday 22:00 JST plus a boot catch-up. Don't update `flake.lock` as part of unrelated changes, and keep CI/local schedules consistent if changing them.
- **Do not make `chaotic` follow `nixpkgs`.** In `flake.nix` it intentionally pins its own nixpkgs revision so chaotic-nyx cache substitutions hit.
- **Keep `sashi.boot.cachyos.nativeOptimization = false`.** Turning on `-march=native` changes the kernel derivation per build CPU, breaking CI/host artifact equality and binary cache substitution.
- **Shared modules must build for both hosts.** sashi-letsnote has no NVIDIA/gaming stack; don't assume `config.hardware.nvidia` or Steam exists there. Host-level toggles use `sashi.*` options (e.g. `sashi.desktop.gaming.enable`, `sashi.develop.virtualisation.enable`).
- **Lanzaboote keys are manual and outside the repo.** `sbctl` keys live in `/var/lib/sbctl`; never commit them. `boot`/`switch` activation fails if keys are missing (build/eval is safe). On sashi-main keys are already enrolled; do not create/enroll keys on sashi-letsnote until its hardware config is real and UEFI/ESP is confirmed. Follow `docs/secureboot.md`; `configurationLimit = 10` is sized to the 1 GiB ESP.
- **NVIDIA patches are temporary.** `system/nvidia/default.nix` backports unmerged 620 open-module fixes from `system/nvidia/patches/`; don't drop them or switch branches without accounting for the DMA mapping bug described there.
- **Noctalia UI state overrides the flake.** Settings UI writes `~/.local/state/noctalia/settings.toml`, which beats declarative config, so home activation deletes it (`removeNoctaliaStateOverride`). Make setting changes in `sashi/lib/` or `hosts/<host>/`, not the UI.
- **Umbriel/Noctalia outputs are keyed by EDID identity, not connector names** (connector numbering changed when the AMD iGPU was disabled on sashi-main).
- **`TAG+="uaccess"` udev rules must sort before `73-seat-late.rules`.** `services.udev.extraRules` becomes `99-local.rules` and silently fails to grant ACLs; install a dedicated `71-*.rules` via `services.udev.packages` as in `system/core/keychron.nix` and `hosts/sashi-main/fiio.nix`.
- Keep `system.stateVersion` / `home.stateVersion` at `26.05` unless intentionally migrating.
