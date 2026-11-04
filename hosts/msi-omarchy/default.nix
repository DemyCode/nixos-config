{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:
{
  imports = [
    ../msi/system.nix
    ../../modules/nixos/home-manager.nix
    inputs.omarchy-nix.nixosModules.default
  ];

  home-manager.users.nixos = ../../home/msi-omarchy.nix;

  omarchy = {
    full_name = "DemyCode";
    email_address = "verycols@gmail.com";
    theme = "tokyo-night";
    theme_overrides.wallpaper_path = "/home/nixos/Pictures/Wallpapers/random_wallpaper.jpg";
    scale = 1;
    monitors = [ ];
    exclude_packages = with pkgs; [
      signal-desktop
      spotify
      dropbox
      typora
      github-desktop
    ];
  };

  nixpkgs.overlays = [
    (final: prev: {
      greetd = prev.greetd // {
        inherit (final) tuigreet;
      };
      blueberry = final.blueman;
    })
  ];

  programs.hyprland.package = lib.mkForce pkgs.hyprland;
  programs.hyprland.portalPackage = lib.mkForce pkgs.xdg-desktop-portal-hyprland;

  programs._1password-gui.polkitPolicyOwners = lib.mkForce [ "nixos" ];

  services.displayManager.sddm.enable = lib.mkForce false;

  services.greetd.settings.default_session.command =
    let
      sessions = config.services.displayManager.sessionData.desktops;
    in
    lib.mkForce (
      lib.concatStringsSep " " [
        "${pkgs.tuigreet}/bin/tuigreet"
        "--time"
        "--remember"
        "--remember-session"
        "--sessions ${sessions}/share/wayland-sessions:${sessions}/share/xsessions"
      ]
    );
}
