{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:

{
  home.packages =
    with pkgs;
    [
      # ── Core CLI ────────────────────────────────────────────────────────────
      neovim
      ripgrep
      fd
      bat
      eza
      fzf
      zoxide
      jq
      yq-go
      delta
      lazygit
      httpie
      tree
      watch
      curl
      wget
      unzip

      # ── GNU tools (macOS ships BSD versions) ────────────────────────────────
      coreutils
      gnused
      gnugrep
      gawk
      findutils

      # ── Cloud / Infra ───────────────────────────────────────────────────────
      awscli2
      tea # Gitea CLI
      # No nixpkgs `cargo`: mise's `rust` provides cargo + rustc as a matched
      # pair. A second, newer cargo on PATH mixes toolchains (proc-macro
      # "can't find crate" errors in `cargo install`).

      # ── Supply chain: `just sbom` / `just scan` ────────────────────────────
      # grype matches the SBOM's CPEs against its vulnerability DB. sbomnix is
      # not installed: its flake drags its own nixpkgs (+2.4 GiB), so
      # `just sbom` runs it on demand from the pinned flake input instead.
      grype

      # ── Secrets (sops-nix, secrets/README.md) ───────────────────────────────
      sops
      age
      ssh-to-age # host SSH key → age recipient for .sops.yaml

      # ── Nix tooling ─────────────────────────────────────────────────────────
      nixd
      nil
      nixfmt
      statix
      deadnix
      nix-direnv
      nvd

      # ── Git / GitHub ────────────────────────────────────────────────────────
      gh
      forgejo-cli
      diffnav # git diff pager (was dlvhdr/formulae tap — broken checksums)

      # ── Kubernetes ──────────────────────────────────────────────────────────
      krew

      # ── Temporal ──────────────────────────────────────────────────────────
      temporal-cli
      temporal

      # ── Hardware keys ───────────────────────────────────────────────────────
      # ykman CLI. Not mise: the GitHub release is a .pkg/.msi + sdist, no
      # binary. Uses the OS PC/SC stack; FIDO subcommands need sudo on macOS.
      yubikey-manager

      # ── Terminal multiplexer ────────────────────────────────────────────────
      # herdr trial (INV-0002), side-by-side with tmux. A flake input rather
      # than nixpkgs (which is on 0.7.5): the version is the tag in flake.nix.
      inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.default

      # ── Misc ────────────────────────────────────────────────────────────────
      starship
      sesh
      direnv
      # mise — installed by programs.mise (home/common/mise.nix); don't duplicate
      gh # GitHub CLI
      btop
      yazi
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
      # ── Linux-only ──────────────────────────────────────────────────────────
      # Only the headless Beelink reaches this list (the workstation uses
      # home/linux/packages.nix). op comes from programs._1password in the
      # host config; there is no 1Password app.

      # kubectl plugins from nixpkgs instead of krew, which the Mac still uses
      # (ctx, ns, cnpg, validate). kubectx ships `kubectx` / `kubens`, not
      # `kubectl ctx`; the kctx alias points at it.
      kubectx
      kubectl-cnpg
      kubectl-validate

      # pdftoppm, which Claude Code uses to read PDFs. The Mac gets it from
      # the poppler brew.
      poppler-utils
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
      # ── macOS-only ──────────────────────────────────────────────────────────
      ghostty-bin
      checkmake
    ];
}
