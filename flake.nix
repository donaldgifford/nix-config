{
  description = "Donald's multi-platform Nix configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.05";

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager-stable = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs-stable";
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

    lazyvim-nix = {
      url = "github:pfassina/lazyvim-nix/a88c488cfd96e1d4274d34d2e35ddbe99dbe5757";
      inputs.nixpkgs.follows = "nixpkgs-stable";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-stable,
      nix-darwin,
      home-manager,
      home-manager-stable,
      ...
    }@inputs:
    {

      # ── NixOS (workstation) ─────────────────────────────────────────────────
      nixosConfigurations.workstation = nixpkgs-stable.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = { inherit inputs; };
        modules = [
          ./hosts/workstation/configuration.nix
          ./hosts/workstation/hardware-configuration.nix

          home-manager-stable.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.users.donald = import ./home/linux.nix;
            home-manager.backupFileExtension = "bak";
            home-manager.extraSpecialArgs = { inherit inputs; };
          }
        ];
      };

      # ── NixOS (beelink) ─────────────────────────────────────────────────────
      # Beelink EQR6 mini PC. Unlike the workstation it tracks the same
      # nixpkgs / home-manager as the Mac and uses the shared home/common
      # modules (home/nixos.nix). See INV-0007 and hosts/beelink/README.md.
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
            home-manager.users.donald = import ./home/nixos.nix;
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
