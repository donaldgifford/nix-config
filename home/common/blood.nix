{
  lib,
  pkgs,
  ...
}:

# Blood (https://blood-lang.org), a pre-alpha language being tried out.
#
# The toolchain comes from mise, not Nix: `blood` in
# config/mise/conf.d/global.toml is the default version on every host, and a
# project sets its own with `blood = "X.Y.Z"` in its mise.toml. mise installs
# upstream's release archive untouched, which Blood needs: the standard
# library only loads in the compiler binary it was built with. On NixOS that
# binary runs through nix-ld, which both Linux hosts enable.
#
# Leave Blood's own version switching alone (`blood update`, `blood toolchain
# use`): `blood update` would replace the binary inside mise's install, and
# the version would no longer be the one mise reports.
#
# What Nix still provides: a C compiler for Blood on Linux, and the Neovim
# files.
let
  # Blood links with the system C compiler. macOS has the Xcode Command Line
  # Tools; NixOS has nothing at a standard path, so Linux gets a clang that
  # links with lld (Blood needs Clang 16+).
  cc = pkgs.clangStdenv.cc.override { inherit (pkgs.llvmPackages) bintools; };
in
{
  # Through mise's own environment, so it reaches every way Blood is started:
  # shells, shims and `mise exec`.
  programs.mise.globalConfig.env = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    BLOOD_CC = "${cc}/bin/cc";
  };

  # Blood's Neovim files (blood/nvim.nix). lazy.nvim loads this directory as
  # a local plugin: config/nvim/lua/plugins/blood.lua.
  xdg.dataFile."nvim/blood-nvim".source = "${pkgs.callPackage ./blood/nvim.nix { }}/editors/nvim";
}
