# Workstation-only Home Manager settings, on top of home/nixos.nix: the Sway
# desktop. Kept for now: the first switch to the shared home happens at the
# machine, and Sway/Wayland may later back a remote desktop. The system half
# (sway, greetd, Nvidia, portals, 1Password app) is hosts/workstation.
{ pkgs, ... }:

{
  imports = [
    ../linux/sway.nix
    ../linux/waybar.nix
    ../linux/wofi.nix
    ../linux/swaylock.nix
  ];

  # The release this home was first activated with. Do not bump on upgrade.
  home.stateVersion = "25.11";

  # Tools the Sway key bindings and waybar call.
  home.packages = with pkgs; [
    wl-clipboard # wl-copy / wl-paste
    grim # screenshot
    slurp # region selection for screenshots
    brightnessctl # brightness keys
    pamixer # volume keys, waybar
    playerctl # media keys
    pavucontrol # volume GUI
  ];

  home.pointerCursor = {
    enable = true;
    name = "Adwaita";
    package = pkgs.adwaita-icon-theme;
    size = 24; # at 2x scale this renders as a normal-sized cursor
    x11.enable = true;
    gtk.enable = true;
  };

  home.sessionVariables = {
    XCURSOR_SIZE = "24";
    XCURSOR_THEME = "Adwaita";
  };
}
