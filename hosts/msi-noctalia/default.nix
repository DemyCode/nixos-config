{ inputs, ... }:
{
  imports = [
    ../msi/system.nix
    ../../modules/nixos/sddm.nix
    ../../modules/nixos/home-manager.nix
    inputs.noctalia.nixosModules.default
  ];

  programs.niri.enable = true;
  services.displayManager.defaultSession = "niri";
  programs.noctalia = {
    enable = true;
    recommendedServices.enable = true;
  };

  home-manager.users.nixos =
    { pkgs, ... }:
    {
      imports = [ ../../home/desktop.nix ];

      xdg.configFile."niri/config.kdl".source = pkgs.replaceVars ./niri.kdl {
        niriSrc = pkgs.niri.src;
      };
    };
}
