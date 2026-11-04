{
  imports = [ ../../modules/nixos/hardware/intel.nix ];
  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "ehci_pci"
    "ahci"
    "usbhid"
    "sd_mod"
    "sr_mod"
  ];
  fileSystems."/" = {
    device = "/dev/disk/by-uuid/4f6a917e-8dd2-4ba0-90b1-e2f758b0790c";
    fsType = "ext4";
  };
}
