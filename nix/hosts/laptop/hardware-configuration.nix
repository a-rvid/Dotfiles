{ lib, modulesPath, ... }:
{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  # INSTALLATION PLACEHOLDERS: replace this entire file with the output of
  # nixos-generate-config after choosing and mounting the encrypted layout.
  boot.initrd.availableKernelModules = [ "nvme" "xhci_pci" "usbhid" ];
  boot.initrd.luks.devices.cryptroot.device = "/dev/disk/by-label/REPLACE_WITH_LUKS_DEVICE";
  fileSystems."/" = {
    device = "/dev/mapper/cryptroot";
    fsType = "btrfs";
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/REPLACE_WITH_EFI_PARTITION";
    fsType = "vfat";
  };
}
