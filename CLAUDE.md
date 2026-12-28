# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Is

Multi-platform Nix flake managing macOS (nix-darwin, `donald-mbp`) and two NixOS hosts (workstation, beelink) from a single `flake.nix`. All three follow the same nixpkgs-unstable and home-manager. Uses Home Manager as a module (not standalone) on both platforms.

## Build Commands

A `justfile` wraps the common operations — run `just` to list them. Key recipes: `just build` (build + `nvd diff`), `just switch`, `just plan [input]` (preview a bump: lock diff + `nvd diff`, nothing written), `just update` (all flake inputs), `just bump <input>`, `just retag herdr vX.Y.Z` (tag-pinned inputs), `just lock-diff`, `just outdated [pkgs…]`, `just check`, `just disk` (store usage + reclaimable), `just clean [days]` (drop old generations + gc, sudo).

Raw commands:

```bash
# macOS — apply system + home-manager changes
sudo darwin-rebuild switch --flake ~/code/nix-config

# NixOS — apply system + home-manager changes (picks the config named after the hostname)
sudo nixos-rebuild switch --flake ~/code/nix-config

# Update all flake inputs
nix flake update

# Check flake evaluates without errors
nix flake check

# Format nix files
nixfmt **/*.nix
```

## Nix Linting

```bash
statix check .     # lint nix files for anti-patterns
deadnix .          # find unused nix code
```

## Architecture

**`flake.nix`** — Entry point. Defines three configurations:
- `darwinConfigurations."donald-mbp"` (aarch64-darwin) — uses `hosts/macbook/darwin.nix` + `home/darwin.nix`
- `nixosConfigurations.workstation` (x86_64-linux, Nvidia, headless) — uses `hosts/workstation/configuration.nix` + `home/nixos.nix` + `home/hosts/workstation.nix`
- `nixosConfigurations.beelink` (x86_64-linux, Beelink EQR6, headless) — uses `hosts/beelink/configuration.nix` + `home/nixos.nix` + `home/hosts/beelink.nix`. Disk layout via disko. Install guide: `hosts/beelink/README.md`. See INV-0007.

`home/nixos.nix` is the shared Linux Home Manager entry (the `home/common` list). Per-host additions and `home.stateVersion` live in `home/hosts/<host>.nix`. Secrets (password hashes) are sops-nix: `secrets/`, `.sops.yaml`, `secrets/README.md`.

**`home/common/`** — Shared Home Manager modules imported by both `home/darwin.nix` and `home/nixos.nix`:
- `configs.nix` — symlinks from `config/` dir into `~/.config` via `mkOutOfStoreSymlink`
- `shell.nix`, `git.nix`, `ssh.nix`, `neovim.nix`, `tmux.nix`, `mise.nix`, `packages.nix`, `fonts.nix`
- `agents.nix` — Claude Code, opencode and Codex (`claude.nix`, `opencode.nix`, `codex.nix`) from the separate `nixpkgs-agents` input, so `flake.lock` gates their versions: `just plan nixpkgs-agents`, `just bump nixpkgs-agents`. Claude Code's version is pinned separately by `home/common/claude-code-manifest.json` (Anthropic's release manifest): `just bump-claude [version]`. See INV-0010.
- `rex.nix` — Rex shell setup, and Amber (Rex plugin manager) built from the tag-pinned `amber-rex` input: `just retag amber-rex vX.Y.Z`, then update `vendorHash`. Plugins are declared in `config/rex/init.lua` and locked in `config/rex/amber-lock.json`. `config/rex/agents.lua` is our own Lua block (DESIGN-0005). `config/rex/NOTES.md` collects what we have found out about Rex's Lua API: read it before writing Rex Lua, and add to it. See INV-0008.

**`home/linux/`** — The old Sway desktop modules (sway, waybar, wofi, swaylock). Not imported by any host; kept for a possible remote desktop on the workstation.

**`config/`** — Raw dotfiles (nvim, ghostty, starship, lazygit, yazi, bat, btop, sesh, eza, etc.) symlinked into `~/.config` by `home/common/configs.nix`. Edit these directly — they are not managed by Nix expressions.

**`hosts/macbook/darwin.nix`** — macOS system config: Homebrew casks/brews/masApps, system defaults, keyboard remapping. Homebrew `cleanup = "zap"` removes anything not declared.

**`hosts/workstation/`** — NixOS system config: Nvidia (open kernel module), headless.

**`hosts/common/headless.nix`** — server setup shared by both NixOS hosts: key-only SSH, Tailscale, network watchdog, rootless Docker, no sleep, linger, `op` CLI only.

**`backup/`** — Historical config iterations. Not used by the active flake.

## Key Patterns

- **`mkOutOfStoreSymlink`**: Config files in `config/` are symlinked (not copied) into the Nix store, so edits take effect immediately without rebuilding.
- **Platform conditionals**: `packages.nix` uses `lib.optionals pkgs.stdenv.hostPlatform.isLinux` / `isDarwin` for platform-specific packages.
- **1Password integration**: SSH agent and git commit signing go through 1Password on both platforms (different socket paths per OS).
- **Inputs follow nixpkgs**: Both `nix-darwin` and `home-manager` inputs follow the same `nixpkgs` to avoid version conflicts.
- **Determinate Nix**: macOS uses Determinate Systems installer (`nix.enable = false` in darwin.nix since Determinate manages the daemon).

## Adding a New Tool/Package

1. **Nix package**: Add to `home/common/packages.nix` (or platform-specific section).
2. **Config files**: Place in `config/<tool>/`, add symlink entry in `home/common/configs.nix`.
3. **Homebrew cask** (macOS GUI app): Add to `hosts/macbook/darwin.nix` under `homebrew.casks`.
4. **New Home Manager module**: Create `home/common/<name>.nix`, import it from both `home/darwin.nix` and `home/nixos.nix`.
