# Workstation-only Home Manager settings, on top of home/nixos.nix. Headless
# like the Beelink; the Sway modules it used to load are still in home/linux/
# for a possible remote desktop.
_:

{
  # The release this home was first activated with. Do not bump on upgrade.
  home.stateVersion = "25.11";
}
