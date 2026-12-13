# Beelink EQR6 — Ryzen 7 6800H, Radeon 680M, 32 GB, 1 TB NVMe, 2x 1 GbE, WiFi 6.
#
# A second workstation-class NixOS host. It differs from hosts/workstation in
# three ways: no Nvidia (the AMD iGPU needs no out-of-tree driver or wlroots
# workarounds), disko owns the disk layout, and it follows the same nixpkgs as
# the Mac. CPU / GPU / SSD defaults come from nixos-hardware (see flake.nix).
# Background and open items: INV-0007. Install steps: ./README.md.
{ pkgs, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ./disk-config.nix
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
  networking.networkmanager.enable = true;

  # ── Locale / Time ───────────────────────────────────────────────────────────
  time.timeZone = "America/Detroit";
  i18n.defaultLocale = "en_US.UTF-8";

  # ── Graphics ────────────────────────────────────────────────────────────────
  # Mesa (radeonsi / RADV) covers GL, Vulkan and VA-API for the 680M.
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  environment.variables = {
    NIXOS_OZONE_WL = "1"; # Electron apps use Wayland
    MOZ_ENABLE_WAYLAND = "1";
    QT_QPA_PLATFORM = "wayland";
    SDL_VIDEODRIVER = "wayland";
    _JAVA_AWT_WM_NONREPARENTING = "1";
  };

  # ── Sway ────────────────────────────────────────────────────────────────────
  # Same desktop as the workstation; the user-level config is home/linux/sway.nix.
  programs.sway = {
    enable = true;
    wrapperFeatures.gtk = true;
    extraPackages = with pkgs; [
      swaylock
      swayidle
      swaybg
      swaynotificationcenter
      waybar
      wofi
      wl-clipboard
      grim
      slurp
      xdg-utils
      xwayland
      foot
      kanshi
    ];
  };

  services.gnome.gnome-keyring.enable = true;

  xdg.portal = {
    enable = true;
    wlr.enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    config.common.default = "*";
  };

  services.greetd = {
    enable = true;
    settings.default_session = {
      command = "${pkgs.tuigreet}/bin/tuigreet --time --cmd sway";
      user = "greeter";
    };
  };

  # ── Audio ───────────────────────────────────────────────────────────────────
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    jack.enable = true;
    wireplumber.enable = true;
  };
  services.pulseaudio.enable = false;

  # ── Bluetooth ───────────────────────────────────────────────────────────────
  hardware.bluetooth.enable = true;
  services.blueman.enable = true;

  # ── Storage ─────────────────────────────────────────────────────────────────
  # Monthly checksum verification of the btrfs volume. (fstrim comes from
  # nixos-hardware's common-pc-ssd.)
  services.btrfs.autoScrub = {
    enable = true;
    fileSystems = [ "/" ];
  };

  # ── SSH ─────────────────────────────────────────────────────────────────────
  # Key-only, no root login. The workstation still allows passwords (INV-0006).
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  # ── Tailscale ───────────────────────────────────────────────────────────────
  # The way in from the Mac. Log in once on the box with `sudo tailscale up`.
  services.tailscale.enable = true;
  networking.firewall.trustedInterfaces = [ "tailscale0" ];

  # ── Docker (rootless) ───────────────────────────────────────────────────────
  # Rootless: the daemon runs as donald, as a user service that lingering
  # starts at boot. Not the `docker` group, which is root by another name:
  # agents run as donald here and must not get root (see #168).
  # setSocketVariable points DOCKER_HOST at the user's socket.
  virtualisation.docker.rootless = {
    enable = true;
    setSocketVariable = true;
  };

  # ── Never sleep ─────────────────────────────────────────────────────────────
  # Reached remotely, so it must stay up. swayidle only locks and blanks the
  # screen; this also stops a stray `systemctl suspend` or a power-key policy.
  systemd.targets = {
    sleep.enable = false;
    suspend.enable = false;
    hibernate.enable = false;
    hybrid-sleep.enable = false;
  };

  # ── DBus / PolicyKit ────────────────────────────────────────────────────────
  services.dbus.enable = true;
  security.polkit.enable = true;

  # ── System Packages ─────────────────────────────────────────────────────────
  # Only what must exist before Home Manager runs, plus GUI apps. CLI tools
  # come from home/common/packages.nix.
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
    firefox
    ghostty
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

  # ── Users ───────────────────────────────────────────────────────────────────
  users.mutableUsers = false;

  # Root has no password: log in as donald and use sudo.
  users.users.root.hashedPassword = "!";

  users.users.donald = {
    isNormalUser = true;
    description = "Donald";
    extraGroups = [
      "wheel"
      "networkmanager"
      "audio"
      "video"
      "input"
    ];
    shell = pkgs.zsh;
    # Same hash and key as hosts/workstation. Committing the hash is an open
    # item in INV-0007.
    hashedPassword = "$6$XEP8iARuOLqjxM7f$JxYe7f2.3S78WHrMWwjwT22sDtO4wkfxXY2gegYAEBaJ1.ID5NsjvVnn6FhIehPSiylqTBpOlzAg8I3dgw./e/";
    # Home-RSA (RSA 4096, held in 1Password on the Mac), the homelab login
    # key from INV-0006. Not the older `donald` Ed25519 key the workstation
    # still accepts.
    openssh.authorizedKeys.keys = [
      "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQC+1rrytuxC/MXh12LYgjCaOA+bD3Xm4tr2QEo9KnQ75AdfnovDafms1Zh+l+rhmS4neuJjt2uaqqXnm/X87nRKlqmiF0q8JEGtgbHEOhACtH7bFGDEmcK0fsdm+s3wtzTShMWpMW1Ilx0YY5Ng0GyVCODFmIO9GiaGshceoDKOlA5LvXjym8xQLoCMDAfRrmQnhVc4qfg2gFWiOktgXKDS7g749BFAZOM0+568l6gc3uEdv/quVa/AX5KHaH45DrY7kMm5z75xv57EVuuDYxtv8j01sjWWlfKxhrWVEuvDIFXU84Gizh4N1LRwfPHbOteWk1fFgOBkF0/6c1DhzkyZswWG6EKvNX0XOrFPVS9LOu6i/rBVI4rS6G2IBJGrY0zuRThzgGQUYvjHMAYSe1wDbkPmAO3PVVBBt2bIDMXH1y9ytzMOk6gRialVsgVUizFnzh/C5mcpgDQ9V8utAPv9rJU2mv5rLEIo5w0dR6hhxZx7czyccxHwvhjy50+KAuO4xuHkSB+BgC7QodsEguLToqKsU5X2BWYbA+IPUTrPVxlhCtTc5wTiPdn0ssnyLx36tn8fAhFjA+x/wMQVg3W+HJIf/EcisoksPg27IToU3Qtt52uCJBuZl6h6/IigFJS0oH1xmaIynAvOdF0Z0tF6wj9rmGYr+0iwJ5XRB5NC9w== Home-RSA"
    ];
    # Start this user's systemd services at boot without a login, so the Rex
    # server (`rex server install`) is up before anyone connects.
    linger = true;
  };
  programs.zsh.enable = true;

  # ── 1Password ───────────────────────────────────────────────────────────────
  # System install so the browser/CLI integration and polkit prompts work.
  programs._1password.enable = true;
  programs._1password-gui = {
    enable = true;
    polkitPolicyOwners = [ "donald" ];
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
