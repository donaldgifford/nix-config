# Shared Home Manager entry for the NixOS hosts (both headless dev boxes):
# the same home/common list as home/darwin.nix, plus the Rex server. Each host
# adds its own module from home/hosts/ (flake.nix) with its stateVersion,
# since that is per machine.
{ config, osConfig, ... }:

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
  ];

  home.username = "donald";
  home.homeDirectory = "/home/donald";

  programs.home-manager.enable = true;

  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
    PAGER = "bat --plain";
    MANPAGER = "sh -c 'col -bx | bat -l man -p'";
  };

  home.sessionPath = [
    "$HOME/.local/bin"
  ];

  # ── Rex server on the tailnet ───────────────────────────────────────────────
  # `rex server install` (run from the Mac, see hosts/beelink/README.md) puts
  # rex in ~/.local/bin and writes rex.service and rex.socket; it may rewrite
  # them, so changes go in a drop-in. --tailscale makes the server its own
  # tailnet node, separate from the system tailscaled, which is how Rex on the
  # phone reaches this machine. Its login is kept in ~/.local/state/rex/tsnet.
  # The name, <hostname>-rex, is set here: `rex server tailscale rename` lasts
  # only until the server restarts (the default name is `rex`).
  #
  # Start Rex at boot. The node only exists while the server runs, so the
  # service is enabled, not just the socket; with linger
  # (hosts/common/headless.nix) the user manager starts at boot without a
  # login. These are the links
  # `systemctl --user enable` makes, declared so a reinstall keeps them. They
  # point at the units `rex server install` writes, so run that before the
  # first switch on a new host: while they dangle, Home Manager's systemd
  # step fails ("Failed to load unit file .../rex.socket") and the switch
  # with it. `force` replaces the links made by hand.
  xdg.configFile =
    let
      unitDir = "${config.xdg.configHome}/systemd/user";
      enable = target: unit: {
        "systemd/user/${target}.wants/${unit}" = {
          source = config.lib.file.mkOutOfStoreSymlink "${unitDir}/${unit}";
          force = true;
        };
      };
    in
    {
      "systemd/user/rex.service.d/tailscale.conf".text = ''
        [Service]
        ExecStart=
        ExecStart=%h/.local/bin/rex server run --log-format text --tailscale --tailscale-hostname ${osConfig.networking.hostName}-rex
      '';
    }
    // enable "default.target" "rex.service"
    // enable "sockets.target" "rex.socket";
}
