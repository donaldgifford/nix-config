{
  description = "Donald's multi-platform Nix configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    # Agent CLIs only (claude-code, opencode, codex; home/common/agents.nix).
    # A separate pin so they can move without a whole-system bump, and so the
    # lock is the one gate for their versions on every host. See INV-0010.
    # nixos-unstable-small, not nixpkgs-unstable: it advances about daily, and
    # nixpkgs-unstable can stall for a week while these ship several releases.
    # The cost is the odd local build when Hydra hasn't reached a package yet.
    nixpkgs-agents.url = "github:NixOS/nixpkgs/nixos-unstable-small";

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    _1password-shell-plugins = {
      url = "github:1Password/shell-plugins";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Trial — see INV-0002. Pinned to a release tag, so `nix flake update herdr`
    # on its own never moves it: bump the tag here, then run that to re-lock.
    # Builds from source (rust); nixpkgs has herdr too but lags (0.7.5 in 26.11).
    # (repo moved ogulcancelik/herdr → herdrdev/herdr; Apache-2.0 since 0.8.0)
    herdr = {
      url = "github:herdrdev/herdr/v0.9.5";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.rust-overlay.follows = "rust-overlay";
    };

    # Only herdr's build toolchain. Top-level so it moves with `nix flake
    # update` / Renovate instead of staying at whatever herdr's tag locked
    # (an old copy used the deprecated stdenv.isLinux / isDarwin).
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Amber, a plugin manager for Rex (INV-0008). Not a flake: the `amber`
    # command and its Lua library are built in home/common/rex.nix. Pinned to
    # a release tag: `just retag amber-rex vX.Y.Z`, then fix vendorHash there.
    amber-rex = {
      url = "github:rawnly/amber/v0.2.5";
      flake = false;
    };

    # SBOMs of the running system (`just sbom`). Upstream flake, not nixpkgs:
    # nixpkgs-unstable's sbomnix fails to build (typepy 2 vs sqliteschema) and
    # 26.05's 1.7.6 can't read names/versions of structuredAttrs packages,
    # dropping ~60% of versions. Deliberately does NOT follow nixpkgs, for the
    # same reason. Tag-pinned: Renovate's nix manager proposes new tags.
    sbomnix.url = "github:tiiuae/sbomnix/v1.9.0";

    # Beelink (INV-0007): declarative partitioning, so the disk layout lives
    # in hosts/beelink/disk-config.nix instead of a bootstrap script.
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Beelink (INV-0007): AMD CPU / iGPU / SSD defaults. We only use its
    # modules; `follows` keeps its own nixpkgs out of the lock file.
    nixos-hardware = {
      url = "github:NixOS/nixos-hardware";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Encrypted secrets (#168). Each host decrypts its own file at activation
    # with an age key derived from its SSH host key. See secrets/README.md.
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nix-darwin,
      home-manager,
      ...
    }@inputs:
    {

      # ── NixOS (workstation) ─────────────────────────────────────────────────
      # Nvidia, headless like the Beelink (hosts/common/headless.nix). Same
      # nixpkgs / home-manager as the Mac and the Beelink, and the shared Linux
      # home (home/nixos.nix) plus home/hosts/workstation.nix.
      nixosConfigurations.workstation = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit inputs; };
        modules = [
          inputs.sops-nix.nixosModules.sops
          ./hosts/workstation/configuration.nix
          ./hosts/workstation/hardware-configuration.nix

          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.users.donald.imports = [
              ./home/nixos.nix
              ./home/hosts/workstation.nix
            ];
            home-manager.backupFileExtension = "bak";
            home-manager.extraSpecialArgs = { inherit inputs; };
          }
        ];
      };

      # ── NixOS (beelink) ─────────────────────────────────────────────────────
      # Beelink EQR6 mini PC, a headless remote dev box: the shared Linux home
      # (home/nixos.nix) plus home/hosts/beelink.nix. See INV-0007 and
      # hosts/beelink/README.md.
      nixosConfigurations.beelink = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit inputs; };
        modules = [
          inputs.disko.nixosModules.disko
          inputs.nixos-hardware.nixosModules.common-cpu-amd
          inputs.nixos-hardware.nixosModules.common-cpu-amd-pstate
          inputs.nixos-hardware.nixosModules.common-gpu-amd
          inputs.nixos-hardware.nixosModules.common-pc-ssd
          inputs.sops-nix.nixosModules.sops
          ./hosts/beelink/configuration.nix

          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.users.donald.imports = [
              ./home/nixos.nix
              ./home/hosts/beelink.nix
            ];
            home-manager.backupFileExtension = "bak";
            home-manager.extraSpecialArgs = { inherit inputs; };
          }
        ];
      };

      # ── macOS (macbook) ─────────────────────────────────────────────────────
      # Replace YOUR-HOSTNAME with: scutil --get LocalHostName
      darwinConfigurations."donald-mbp" = nix-darwin.lib.darwinSystem {
        system = "aarch64-darwin";
        specialArgs = { inherit inputs; };
        modules = [
          inputs.sops-nix.darwinModules.sops
          ./hosts/macbook/darwin.nix

          home-manager.darwinModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.users.donaldgifford = import ./home/darwin.nix;
            home-manager.backupFileExtension = "bak";
            home-manager.extraSpecialArgs = { inherit inputs; };
          }
        ];
      };
    };
}
