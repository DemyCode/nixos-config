{ pkgs, ... }:
{
  imports = [
    ./base.nix
    ./audio.nix
  ];
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.kernelPackages = pkgs.linuxPackages_latest;
  services.xserver.enable = true;
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.graphics.enable = true;
  hardware.nvidia = {
    modesetting.enable = true;
    powerManagement.finegrained = false;
    open = true;
    nvidiaSettings = true;
  };

  home-manager.users.nixos =
    { pkgs, ... }:
    {
      imports = [ ../../home/linux.nix ];
      home.username = "nixos";
      home.packages = with pkgs; [
        tor-browser
        thunderbird
        jellyfin-desktop
        appflowy
        spotify
      ];
    };
}
