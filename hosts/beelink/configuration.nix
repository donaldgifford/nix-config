# Beelink EQR6 — Ryzen 7 6800H, Radeon 680M, 32 GB, 1 TB NVMe, 2x 1 GbE, WiFi 6.
#
# A headless remote dev box, reached over SSH, Tailscale and Rex. It differs
# from hosts/workstation in that it has no desktop and no Nvidia, disko owns
# the disk layout, and it follows the same nixpkgs as the Mac. CPU / GPU / SSD
# defaults come from nixos-hardware (see flake.nix).
# Background and open items: INV-0007. Install steps: ./README.md.
{ config, pkgs, ... }:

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
  networking.networkmanager = {
    enable = true;
    # Intel WiFi cards are known to drop off when idle with power saving on,
    # and this box is reached over WiFi with nobody on site.
    wifi.powersave = false;
  };

  # Brings the network back with nobody on site (there is no KVM). Every
  # minute, ping the default gateway, or 1.1.1.1 if it does not answer. After
  # 5 failed minutes restart NetworkManager; after 15, reboot. No reboot in
  # the first 30 minutes after boot, so a long outage (the router down)
  # reboots at most about every 45 minutes instead of looping. The count is
  # in /run, so a reboot resets it. Log: `journalctl -u net-watchdog`.
  systemd.services.net-watchdog = {
    description = "Restart networking, then reboot, if the network stays down";
    path = with pkgs; [
      iputils
      iproute2
      gawk
      coreutils
      systemd
    ];
    serviceConfig.Type = "oneshot";
    script = ''
      state=/run/net-watchdog
      gw=$(ip -4 route show default | awk '{ print $3; exit }')
      if { [ -n "$gw" ] && ping -c 3 -W 2 "$gw" >/dev/null 2>&1; } \
        || ping -c 3 -W 2 1.1.1.1 >/dev/null 2>&1; then
        rm -f "$state"
        exit 0
      fi
      fails=$(( $(cat "$state" 2>/dev/null || echo 0) + 1 ))
      echo "$fails" > "$state"
      echo "network unreachable for $fails checks"
      if [ "$fails" -eq 5 ]; then
        echo "restarting NetworkManager"
        systemctl restart NetworkManager
      elif [ "$fails" -ge 15 ] && [ "$(cut -d. -f1 /proc/uptime)" -gt 1800 ]; then
        echo "rebooting"
        systemctl reboot
      fi
    '';
  };
  systemd.timers.net-watchdog = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "5min";
      OnUnitActiveSec = "1min";
    };
  };

  # ── Locale / Time ───────────────────────────────────────────────────────────
  time.timeZone = "America/Detroit";
  i18n.defaultLocale = "en_US.UTF-8";

  # ── Headless ────────────────────────────────────────────────────────────────
  # A remote dev box: no desktop, audio or Bluetooth. A monitor gets a text
  # console login. The workstation keeps the Sway desktop.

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
  # Reached remotely, so it must stay up: stops a stray `systemctl suspend`
  # or a power-key policy.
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
    # key from INV-0006. Not the older `donald` Ed25519 key the workstation
    # still accepts.
    openssh.authorizedKeys.keys = [
      "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQC+1rrytuxC/MXh12LYgjCaOA+bD3Xm4tr2QEo9KnQ75AdfnovDafms1Zh+l+rhmS4neuJjt2uaqqXnm/X87nRKlqmiF0q8JEGtgbHEOhACtH7bFGDEmcK0fsdm+s3wtzTShMWpMW1Ilx0YY5Ng0GyVCODFmIO9GiaGshceoDKOlA5LvXjym8xQLoCMDAfRrmQnhVc4qfg2gFWiOktgXKDS7g749BFAZOM0+568l6gc3uEdv/quVa/AX5KHaH45DrY7kMm5z75xv57EVuuDYxtv8j01sjWWlfKxhrWVEuvDIFXU84Gizh4N1LRwfPHbOteWk1fFgOBkF0/6c1DhzkyZswWG6EKvNX0XOrFPVS9LOu6i/rBVI4rS6G2IBJGrY0zuRThzgGQUYvjHMAYSe1wDbkPmAO3PVVBBt2bIDMXH1y9ytzMOk6gRialVsgVUizFnzh/C5mcpgDQ9V8utAPv9rJU2mv5rLEIo5w0dR6hhxZx7czyccxHwvhjy50+KAuO4xuHkSB+BgC7QodsEguLToqKsU5X2BWYbA+IPUTrPVxlhCtTc5wTiPdn0ssnyLx36tn8fAhFjA+x/wMQVg3W+HJIf/EcisoksPg27IToU3Qtt52uCJBuZl6h6/IigFJS0oH1xmaIynAvOdF0Z0tF6wj9rmGYr+0iwJ5XRB5NC9w== Home-RSA"
    ];
    # Start this user's systemd services at boot without a login, so the Rex
    # server (`rex server install`) is up before anyone connects.
    linger = true;
  };
  programs.zsh = {
    enable = true;
    # Off: /etc/zshrc would export the GNU default LS_COLORS, which overrides
    # eza's theme (EZA_CONFIG_DIR, set by `theme`). nix-darwin sets none, so
    # this matches the Mac.
    enableLsColors = false;
  };

  # ── 1Password ───────────────────────────────────────────────────────────────
  # The op CLI only. No desktop app: it is what raises the approval prompts,
  # and nobody is at this box to answer them. Without the app, op signs in
  # with `op account add` / `op signin` or a service account token, and there
  # is no 1Password SSH agent: git uses the box's own ~/.ssh/github key.
  programs._1password.enable = true;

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
