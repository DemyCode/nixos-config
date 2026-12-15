{
  imports = [
    ../msi/system.nix
    ../../modules/nixos/home-manager.nix
  ];

  services.desktopManager.cosmic.enable = true;
  services.displayManager.cosmic-greeter.enable = true;

  home-manager.users.nixos.imports = [ ../../home/desktop.nix ];
}
