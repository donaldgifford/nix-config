# Workstation-only Home Manager settings, on top of home/nixos.nix. Headless
# like the Beelink; the Sway modules it used to load are still in home/linux/
# for a possible remote desktop.
_:

{
  # The release this home was first activated with. Do not bump on upgrade.
  home.stateVersion = "25.11";

  # Names this machine in Claude Code's telemetry (resource block, metric
  # labels, events). No spaces in the value. See home/common/claude.nix.
  programs.claude-code.settings.env.OTEL_RESOURCE_ATTRIBUTES = "host.name=workstation";
  programs.codex.settings.otel.resource_attributes."host.name" = "workstation";
}
