{ pkgs, ... }:

# exe: exe.dev commands over its HTTPS API, with the API token read from
# 1Password on each call (nothing stored on disk). `exe new --name=NAME`
# creates a VM. A command on PATH, same shape as temporal-oidc. `op` is not
# a runtime input on purpose: the script uses the one already on PATH, which
# is the build that talks to the 1Password app.
let
  exe = pkgs.writeShellApplication {
    name = "exe";
    runtimeInputs = with pkgs; [
      curl
      coreutils
    ];
    text = builtins.readFile ./exe-dev/exe.sh;
  };

  # exe-vm-up NAME: `exe new`, then Rex's own remote install over SSH, so the
  # VM shows up as a Rex host. `rex` also comes from PATH: it has to be the
  # CLI that matches the running Rex server ($REX_BIN_DIR).
  exe-vm-up = pkgs.writeShellApplication {
    name = "exe-vm-up";
    runtimeInputs = [
      exe
      pkgs.jq
      pkgs.coreutils
    ];
    # rex-tailnet-node.sh is not run here: exe-vm-up pipes it to bash on the
    # VM over ssh, so it only needs to exist as a file.
    text = ''
      TAILNET_NODE_SCRIPT=${./exe-dev/rex-tailnet-node.sh}
    ''
    + builtins.readFile ./exe-dev/exe-vm-up.sh;
  };
in
{
  home.packages = [
    exe
    exe-vm-up
  ];
}
