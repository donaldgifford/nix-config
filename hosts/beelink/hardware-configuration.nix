# Generated on the Beelink by nixos-anywhere (nixos-generate-config) during
# install. Regenerate with:
#
#   nixos-generate-config --no-filesystems --show-hardware-config
#
# `--no-filesystems` matters: disko (disk-config.nix) owns fileSystems and
# swapDevices, and a second definition here would conflict.
{
  config,
  lib,
  modulesPath,
  ...
}:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "usbhid"
    "usb_storage"
    "sd_mod"
  ];
  boot.initrd.kernelModules = [ ];
  boot.kernelModules = [ "kvm-amd" ];
  boot.extraModulePackages = [ ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
