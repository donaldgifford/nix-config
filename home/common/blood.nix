{ pkgs, ... }:

# Blood (https://blood-lang.org), a pre-alpha language being tried out.
# Packaged here because nixpkgs does not carry it: see blood/package.nix.
# This is the default version, for unpinned projects: `just bump-blood`.
# `blood update` refuses to touch it, and `blood toolchain default` has no
# effect because ~/.blood/bin is not on PATH.
#
# A project picks its own version with `blood toolchain use X.Y.Z`. `blood`
# then downloads that toolchain to ~/.blood/toolchains and runs it, outside
# Nix, so old ones have to be deleted by hand.
{
  home.packages = [ (pkgs.callPackage ./blood/package.nix { }) ];

  # Blood's Neovim files, from the same release (blood/nvim.nix). lazy.nvim
  # loads this directory as a local plugin: config/nvim/lua/plugins/blood.lua.
  xdg.dataFile."nvim/blood-nvim".source = "${pkgs.callPackage ./blood/nvim.nix { }}/editors/nvim";
}
