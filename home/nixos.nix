# Home Manager entry for NixOS hosts that share the Mac's modules: the same
# home/common list as home/darwin.nix, plus the Sway desktop from home/linux.
#
# Used by the Beelink. The workstation is still on home/linux.nix, the older
# fork with its own copies of shell / git / ssh / tmux / mise / neovim; it
# moves here once this entry has been proven on real hardware (INV-0007).
{ pkgs, ... }:

{
  imports = [
    ./common/configs.nix
    ./common/shell.nix
    ./common/atuin.nix
    ./common/git.nix
    ./common/ssh.nix
    ./common/neovim.nix
    ./common/tmux.nix
    ./common/mise.nix
    ./common/packages.nix
    ./common/claude.nix
    ./common/fonts.nix
    ./common/onepassword-plugins.nix
    ./common/ci-status.nix
    ./common/rex.nix
    # Not ./common/temporal-oidc.nix: it stores its refresh token in the macOS
    # Keychain.

    # Desktop (Linux only)
    ./linux/sway.nix
    ./linux/waybar.nix
    ./linux/wofi.nix
    ./linux/swaylock.nix
  ];

  home.username = "donald";
  home.homeDirectory = "/home/donald";
  home.stateVersion = "26.11";

  programs.home-manager.enable = true;

  home.pointerCursor = {
    enable = true;
    name = "Adwaita";
    package = pkgs.adwaita-icon-theme;
    size = 24;
    x11.enable = true;
    gtk.enable = true;
  };

  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
    PAGER = "bat --plain";
    MANPAGER = "sh -c 'col -bx | bat -l man -p'";
    # 1Password SSH agent — Linux path
    SSH_AUTH_SOCK = "$HOME/.1password/agent.sock";
  };

  home.sessionPath = [
    "$HOME/.local/bin"
  ];

  # ── Rex server on the tailnet ───────────────────────────────────────────────
  # `rex server install` (run from the Mac, see hosts/beelink/README.md) puts
  # rex in ~/.local/bin and writes rex.service and rex.socket; it may rewrite
  # them, so changes go in a drop-in. --tailscale makes the server its own
  # tailnet node, separate from the system tailscaled, which is how Rex on the
  # phone reaches this machine. The node only exists while the server runs,
  # so rex.service is also enabled once by hand (`systemctl --user enable
  # rex.service`) to start it at boot instead of on the first local `rex`.
  xdg.configFile."systemd/user/rex.service.d/tailscale.conf".text = ''
    [Service]
    ExecStart=
    ExecStart=%h/.local/bin/rex server run --log-format text --tailscale
  '';
}
