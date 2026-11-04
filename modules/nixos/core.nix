{
  imports = [ ../shared/nix.nix ];
  networking.networkmanager.enable = true;
  nix.gc.automatic = true;
}
