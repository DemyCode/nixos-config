{ pkgs, ... }:
{
  imports = [ ./linux.nix ];
  home.username = "nixos";
  home.packages = with pkgs; [
    tor-browser
    thunderbird
    jellyfin-desktop
    appflowy
    spotify
    opencode-desktop
  ];
}
