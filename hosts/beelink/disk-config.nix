# Disk layout for the Beelink EQR6, applied by disko at install time and used
# to generate the fileSystems / swapDevices entries afterwards. Same shape as
# the workstation's hand-made layout (scripts/nixos-bootstrap.sh): 1G ESP,
# 16G swap, btrfs with @ / @home / @nix / @log / @snapshots.
#
# WARNING: installing with this file wipes `device`. Check it with `lsblk` on
# the machine first — a second M.2 drive can change which disk is nvme0n1.
# See hosts/beelink/README.md.
let
  btrfsOpts = [
    "compress=zstd:3"
    "noatime"
  ];
in
{
  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/nvme0n1";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        swap = {
          size = "16G";
          content = {
            type = "swap";
            discardPolicy = "both";
          };
        };
        root = {
          size = "100%";
          content = {
            type = "btrfs";
            extraArgs = [
              "-L"
              "nixos"
              "-f"
            ];
            subvolumes = {
              "@" = {
                mountpoint = "/";
                mountOptions = btrfsOpts;
              };
              "@home" = {
                mountpoint = "/home";
                mountOptions = btrfsOpts;
              };
              "@nix" = {
                mountpoint = "/nix";
                mountOptions = btrfsOpts;
              };
              "@log" = {
                mountpoint = "/var/log";
                mountOptions = btrfsOpts;
              };
              "@snapshots" = {
                mountpoint = "/.snapshots";
                mountOptions = btrfsOpts;
              };
            };
          };
        };
      };
    };
  };
}
