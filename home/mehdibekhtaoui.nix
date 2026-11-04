{ pkgs, ... }:
{
  imports = [ ./standalone.nix ];
  home.username = "mehdibekhtaoui";
  home.packages = with pkgs; [
    cloudflared
    python311
  ];
}
