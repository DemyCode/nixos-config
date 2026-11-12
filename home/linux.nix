{ config, ... }:
{
  imports = [ ./base.nix ];
  home.homeDirectory = "/home/${config.home.username}";
  home.file.".config/kitty/kitty.conf".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/nixos-config/kitty/kitty.conf";
}
