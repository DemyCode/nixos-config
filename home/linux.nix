{ config, ... }:
{
  imports = [
    ./base.nix
    ./kitty.nix
  ];
  home.homeDirectory = "/home/${config.home.username}";
}
