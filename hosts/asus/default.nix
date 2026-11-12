{ config, ... }:
{
  imports = [
    ../../modules/nixos/hardware/amd.nix
    ../../modules/nixos/workstation.nix
    ../../modules/nixos/home-manager.nix
  ];

  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "ahci"
    "usbhid"
  ];
  fileSystems."/" = {
    device = "/dev/disk/by-uuid/4776d112-3c02-483c-8ad9-cc3f5bc0b444";
    fsType = "ext4";
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/FCD1-2C3C";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };
  swapDevices = [ { device = "/dev/disk/by-uuid/e9dd4d5c-c267-40ed-a3aa-56eea2a8e539"; } ];

  home-manager.users.nixos = ../../home/desktop.nix;

  services.displayManager.gdm.enable = true;
  services.desktopManager.gnome.enable = true;

  hardware.nvidia.powerManagement.enable = false;
  hardware.nvidia.package = config.boot.kernelPackages.nvidiaPackages.beta;
}
