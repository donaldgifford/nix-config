# Shared Home Manager entry for the NixOS hosts: the same home/common list as
# home/darwin.nix. Each host adds its own module from home/hosts/ (flake.nix):
# the Beelink its Rex server, the workstation its Sway desktop. stateVersion
# is set there too, since it is per machine.
_:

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
}
