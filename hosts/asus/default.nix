{ config, ... }:
{
  imports = [
    ./hardware.nix
    ../../modules/nixos/workstation.nix
    ../../modules/nixos/home-manager.nix
  ];

  home-manager.users.nixos = ../../home/desktop.nix;

  services.displayManager.gdm.enable = true;
  services.desktopManager.gnome.enable = true;

  hardware.nvidia.powerManagement.enable = false;
  hardware.nvidia.package = config.boot.kernelPackages.nvidiaPackages.beta;
}
