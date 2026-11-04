{ inputs, ... }:
{
  imports = [
    inputs.nixos-wsl.nixosModules.default
    ../../modules/nixos/base.nix
    ../../modules/nixos/home-manager.nix
  ];

  home-manager.users.nixos = ../../home/wsl.nix;

  wsl.enable = true;
  wsl.defaultUser = "nixos";
}
