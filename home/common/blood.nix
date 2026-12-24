{ pkgs, ... }:

# Blood (https://blood-lang.org), a pre-alpha language being tried out.
# Packaged here because nixpkgs does not carry it: see blood/package.nix.
# `blood update` and per-project version pins install extra toolchains under
# ~/.blood, outside Nix.
{
  home.packages = [ (pkgs.callPackage ./blood/package.nix { }) ];
}
