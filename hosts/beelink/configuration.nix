# Beelink EQR6 — Ryzen 7 6800H, Radeon 680M, 32 GB, 1 TB NVMe, 2x 1 GbE, WiFi 6.
#
# A headless remote dev box, reached over SSH, Tailscale and Rex; the server
# setup it shares with hosts/workstation is ../common/headless.nix. Unlike the
# workstation it has no Nvidia and disko owns the disk layout. CPU / GPU / SSD
# defaults come from nixos-hardware (see flake.nix).
# Background and open items: INV-0007. Install steps: ./README.md.
{ config, pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./disk-config.nix
    ../common/headless.nix
    (import ../common/claude-secrets.nix { user = "donald"; })
  ];

  # ── Boot ────────────────────────────────────────────────────────────────────
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 5;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.supportedFilesystems = [ "btrfs" ];

  # ── Firmware ────────────────────────────────────────────────────────────────
  # amdgpu, the Intel WiFi/Bluetooth card and the Realtek NICs all load
  # firmware blobs; this also turns on AMD microcode updates.
  hardware.enableRedistributableFirmware = true;
  services.fwupd.enable = true;

  # ── Networking ──────────────────────────────────────────────────────────────
  networking.hostName = "beelink";

  # ── Locale / Time ───────────────────────────────────────────────────────────
  time.timeZone = "America/Detroit";
  i18n.defaultLocale = "en_US.UTF-8";

  # ── Headless ────────────────────────────────────────────────────────────────
  # A remote dev box: no desktop, audio or Bluetooth. A monitor gets a text
  # console login.

  # ── Graphics ────────────────────────────────────────────────────────────────
  # Mesa (radeonsi / RADV) covers GL, Vulkan and VA-API for the 680M. Kept
  # without a desktop for GPU compute and video work in containers.
  hardware.graphics.enable = true;

  # ── Storage ─────────────────────────────────────────────────────────────────
  # Monthly checksum verification of the btrfs volume. (fstrim comes from
  # nixos-hardware's common-pc-ssd.)
  services.btrfs.autoScrub = {
    enable = true;
    fileSystems = [ "/" ];
  };

  # ── System Packages ─────────────────────────────────────────────────────────
  # Only what must exist before Home Manager runs. CLI tools come from
  # home/common/packages.nix.
  environment.systemPackages = with pkgs; [
    git
    vim
    wget
    curl
    htop
    pciutils
    usbutils
    file
    unzip
    zip
    btrfs-progs
    # TERM=xterm-ghostty, for SSH sessions from Ghostty on the Mac. Only the
    # terminfo, not the app.
    ghostty.terminfo
    gcc
    gnumake
    pkg-config
  ];

  # ── Nix LD ──────────────────────────────────────────────────────────────────
  # mise and Mason download generic-Linux binaries; this lets them run.
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      stdenv.cc.cc.lib
      zlib
      openssl
      glib
      libgcc
    ];
  };

  # ── Fonts ───────────────────────────────────────────────────────────────────
  fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    nerd-fonts.jetbrains-mono
  ];

  # ── Secrets (sops-nix) ──────────────────────────────────────────────────────
  # secrets/beelink.yaml, decrypted at activation with an age key derived
  # from this host's SSH host key (recipients: .sops.yaml). See
  # secrets/README.md.
  sops = {
    defaultSopsFile = ../../secrets/beelink.yaml;
    age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
    # Decrypted before users are created, for hashedPasswordFile below.
    secrets.donald-password-hash.neededForUsers = true;
  };

  # ── Users ───────────────────────────────────────────────────────────────────
  # With mutableUsers off, a password file the host cannot decrypt leaves
  # donald with no password (no sudo, though SSH keys still work). Check the
  # secret decrypts on the host before switching: secrets/README.md.
  users.mutableUsers = false;

  # Root has no password: log in as donald and use sudo.
  users.users.root.hashedPassword = "!";

  users.users.donald = {
    isNormalUser = true;
    description = "Donald";
    extraGroups = [
      "wheel"
      "networkmanager"
      "video" # /dev/dri render node for GPU compute
    ];
    shell = pkgs.zsh;
    # The hash lives in secrets/beelink.yaml (#168), not in this file.
    hashedPasswordFile = config.sops.secrets.donald-password-hash.path;
    # Home-RSA (RSA 4096, held in 1Password on the Mac), the homelab login
    # key from INV-0006.
    openssh.authorizedKeys.keys = [
      "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQC+1rrytuxC/MXh12LYgjCaOA+bD3Xm4tr2QEo9KnQ75AdfnovDafms1Zh+l+rhmS4neuJjt2uaqqXnm/X87nRKlqmiF0q8JEGtgbHEOhACtH7bFGDEmcK0fsdm+s3wtzTShMWpMW1Ilx0YY5Ng0GyVCODFmIO9GiaGshceoDKOlA5LvXjym8xQLoCMDAfRrmQnhVc4qfg2gFWiOktgXKDS7g749BFAZOM0+568l6gc3uEdv/quVa/AX5KHaH45DrY7kMm5z75xv57EVuuDYxtv8j01sjWWlfKxhrWVEuvDIFXU84Gizh4N1LRwfPHbOteWk1fFgOBkF0/6c1DhzkyZswWG6EKvNX0XOrFPVS9LOu6i/rBVI4rS6G2IBJGrY0zuRThzgGQUYvjHMAYSe1wDbkPmAO3PVVBBt2bIDMXH1y9ytzMOk6gRialVsgVUizFnzh/C5mcpgDQ9V8utAPv9rJU2mv5rLEIo5w0dR6hhxZx7czyccxHwvhjy50+KAuO4xuHkSB+BgC7QodsEguLToqKsU5X2BWYbA+IPUTrPVxlhCtTc5wTiPdn0ssnyLx36tn8fAhFjA+x/wMQVg3W+HJIf/EcisoksPg27IToU3Qtt52uCJBuZl6h6/IigFJS0oH1xmaIynAvOdF0Z0tF6wj9rmGYr+0iwJ5XRB5NC9w== Home-RSA"
    ];
  };

  # ── Nix ─────────────────────────────────────────────────────────────────────
  nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      auto-optimise-store = true;
      trusted-users = [
        "root"
        "donald"
      ];
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };
  };

  nixpkgs.config.allowUnfree = true;

  # The release this machine was first installed with. Do not bump on upgrade.
  system.stateVersion = "26.11";
}
