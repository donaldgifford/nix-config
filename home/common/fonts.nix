{
  config,
  pkgs,
  lib,
  ...
}:

let
  # The .ttf files are gitignored, so a checkout without them (any clone,
  # or a flake fetched from GitHub) has no fonts/ directory. Test with path
  # `+`, not "${fontDir}/…": interpolation copies fontDir to the store first,
  # and that fails when the directory is missing.
  fontDir = ./fonts;
  hasBerkeleyMono = builtins.pathExists (fontDir + "/BerkeleyMonoNerdFontRegular");

  targetPrefix = if pkgs.stdenv.hostPlatform.isDarwin then "Library/Fonts" else ".local/share/fonts";
in
{
  home.activation.installFonts = lib.mkIf hasBerkeleyMono (
    lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      mkdir -p "$HOME/${targetPrefix}/BerkeleyMonoNFRegular"
      mkdir -p "$HOME/${targetPrefix}/BerkeleyMonoNFSemiCondensed"
      cp -f ${fontDir}/BerkeleyMonoNerdFontRegular/*.ttf "$HOME/${targetPrefix}/BerkeleyMonoNFRegular/"
      cp -f ${fontDir}/BerkeleyMonoNerdFontSemiCondensed/*.ttf "$HOME/${targetPrefix}/BerkeleyMonoNFSemiCondensed/"
    ''
  );
}
