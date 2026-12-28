{
  agentsPkgs,
  lib,
  pkgs,
  ...
}:

{
  # Package only for now; ~/.codex/config.toml stays unmanaged.
  programs.codex = {
    enable = true;
    package = agentsPkgs.codex;
  };

  # Codex's Linux sandbox runs commands under bubblewrap. Without `bwrap` on
  # PATH it warns at startup and falls back to a copy bundled in the binary.
  home.packages = lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.bubblewrap ];
}
