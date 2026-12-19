# Beelink-only Home Manager settings, on top of home/nixos.nix. Headless: no
# desktop modules.
{ config, ... }:

{
  # The release this home was first activated with. Do not bump on upgrade.
  home.stateVersion = "26.11";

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
