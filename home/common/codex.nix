{ agentsPkgs, ... }:

{
  # Package only for now; ~/.codex/config.toml stays unmanaged.
  programs.codex = {
    enable = true;
    package = agentsPkgs.codex;
  };
}
