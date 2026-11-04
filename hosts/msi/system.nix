{
  config,
  pkgs,
  lib,
  ...
}:
{
  imports = [
    ./hardware.nix
    ./packages.nix
    ./backup.nix
    ../../modules/nixos/workstation.nix
    ../../modules/nixos/locale.nix
    ../../modules/nixos/openssh.nix
  ];

  nixpkgs.config.problems.handlers."gtk+".broken = "warn";
  hardware.enableRedistributableFirmware = true;

  i18n.extraLocaleSettings = lib.genAttrs [
    "LC_ADDRESS"
    "LC_IDENTIFICATION"
    "LC_MEASUREMENT"
    "LC_MONETARY"
    "LC_NAME"
    "LC_NUMERIC"
    "LC_PAPER"
    "LC_TELEPHONE"
    "LC_TIME"
  ] (_: "fr_FR.UTF-8");

  services.displayManager.sddm.enable = true;
  services.displayManager.sddm.wayland.enable = true;
  services.desktopManager.plasma6.enable = true;
  services.printing.enable = true;

  programs.steam.enable = true;
  programs.obs-studio = {
    enable = true;
    enableVirtualCamera = true;
  };
  programs.fish.enable = true;
  programs.appimage.enable = true;
  programs.appimage.binfmt = true;
  programs.virt-manager.enable = true;

  hardware.bluetooth.settings.General = {
    Privacy = "device";
    JustWorksRepairing = "always";
    Class = "0x000100";
    FastConnectable = "true";
  };
  hardware.xone.enable = true;
  hardware.nvidia-container-toolkit.enable = true;
  hardware.nvidia.powerManagement.enable = true;
  hardware.nvidia.package = config.boot.kernelPackages.nvidiaPackages.stable;

  services.udev.packages = [
    (pkgs.writeTextDir "lib/udev/rules.d/70-xbox-bluetooth-hidraw.rules" ''
      KERNEL=="hidraw*", KERNELS=="*045E:*", MODE="0660", TAG+="uaccess"
    '')
  ];

  services.fwupd.enable = false;
  services.mullvad-vpn.enable = true;
  services.mullvad-vpn.gui.enable = true;
  services.cloudflare-warp.enable = true;
  systemd.services.cloudflare-warp = {
    wantedBy = lib.mkForce [ ];
    conflicts = [ "mullvad-daemon.service" ];
  };
  services.swapspace.enable = true;
  networking.firewall.allowedTCPPorts = [ 57621 ];

  users.groups.libvirtd.members = [ "your_username" ];
  virtualisation.libvirtd.enable = true;
  virtualisation.spiceUSBRedirection.enable = true;
  users.users.nixos.extraGroups = [
    "adbusers"
    "kvm"
  ];
}
