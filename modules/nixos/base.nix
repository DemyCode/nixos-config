{
  imports = [
    ./core.nix
    ./bluetooth.nix
    ./hints.nix
  ];
  networking.hostName = "nixos";
  programs.nix-ld.enable = true;
  users.users.nixos = {
    isNormalUser = true;
    extraGroups = [
      "networkmanager"
      "wheel"
      "docker"
    ];
  };
  nix.settings.trusted-users = [ "nixos" ];
  nix.settings.auto-optimise-store = true;
  nix.gc.options = "--delete-older-than 14d";
  virtualisation.docker.enable = true;
  services.blueman.enable = true;
  systemd.coredump.settings.Coredump.MaxUse = "2G";
  system.stateVersion = "24.11";
}
