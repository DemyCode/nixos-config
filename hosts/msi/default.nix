{
  imports = [
    ./system.nix
    ../../modules/nixos/home-manager.nix
  ];
  home-manager.users.nixos = ../../home/msi.nix;
}
