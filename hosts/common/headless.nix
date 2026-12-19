# Shared by the headless NixOS hosts (the Beelink and the workstation):
# remote dev boxes reached over SSH, Tailscale and Rex, often with nobody on
# site and no KVM. Host-specific hardware, users and secrets stay in each
# hosts/<host>/configuration.nix.
{ pkgs, ... }:

{
  # ── Networking ──────────────────────────────────────────────────────────────
  networking.networkmanager = {
    enable = true;
    # Intel WiFi cards are known to drop off when idle with power saving on,
    # and these boxes are reached over WiFi with nobody on site.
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

  # ── SSH ─────────────────────────────────────────────────────────────────────
  # Key-only, no root login (#168, INV-0006).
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

  # Start donald's systemd services at boot without a login, so the Rex
  # server (home/nixos.nix) and rootless Docker are up before anyone connects.
  users.users.donald.linger = true;

  programs.zsh = {
    enable = true;
    # Off: /etc/zshrc would export the GNU default LS_COLORS, which overrides
    # eza's theme (EZA_CONFIG_DIR, set by `theme`). nix-darwin sets none, so
    # this matches the Mac.
    enableLsColors = false;
  };

  # ── 1Password ───────────────────────────────────────────────────────────────
  # The op CLI only. No desktop app: it is what raises the approval prompts,
  # and nobody is at these boxes to answer them. Without the app, op signs in
  # with a service account token (~/.config/op/service-account-token, read by
  # home/common/shell.nix), and there is no 1Password SSH agent: git uses the
  # box's own ~/.ssh/github key.
  programs._1password.enable = true;
}
