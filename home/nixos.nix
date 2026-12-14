# Home Manager entry for NixOS hosts that share the Mac's modules: the same
# home/common list as home/darwin.nix, with no desktop.
#
# Used by the headless Beelink. The workstation is still on home/linux.nix,
# the older fork with its own copies of shell / git / ssh / tmux / mise /
# neovim; when it moves here it adds the Sway modules from home/linux itself
# (INV-0007).
{ config, ... }:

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
    # No desktop: the Beelink is headless. The workstation's Sway modules are
    # in ./linux.
  ];

  home.username = "donald";
  home.homeDirectory = "/home/donald";
  home.stateVersion = "26.11";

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
  # The name is set here: `rex server tailscale rename` lasts only until the
  # server restarts (the default name is `rex`).
  #
  # Start Rex at boot. The node only exists while the server runs, so the
  # service is enabled, not just the socket; with linger (hosts/beelink) the
  # user manager starts at boot without a login. These are the links
  # `systemctl --user enable` makes, declared so a reinstall keeps them. They
  # point at the units `rex server install` writes; until it has run they
  # dangle and systemd ignores them. `force` replaces the links made by hand.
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
        ExecStart=%h/.local/bin/rex server run --log-format text --tailscale --tailscale-hostname beelink-rex
      '';
    }
    // enable "default.target" "rex.service"
    // enable "sockets.target" "rex.socket";
}
