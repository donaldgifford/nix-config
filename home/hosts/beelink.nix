# Beelink-only Home Manager settings, on top of home/nixos.nix.
_:

{
  # The release this home was first activated with. Do not bump on upgrade.
  home.stateVersion = "26.11";

  # Names this machine in Claude Code's telemetry (resource block, metric
  # labels, events). No spaces in the value. See home/common/claude.nix.
  programs.claude-code.settings.env.OTEL_RESOURCE_ATTRIBUTES = "host.name=beelink";
  programs.codex.settings.otel.resource_attributes."host.name" = "beelink";
}
