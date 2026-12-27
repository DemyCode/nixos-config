{ inputs, ... }:
{
  imports = [
    ../msi/system.nix
    ../../modules/nixos/niri.nix
    inputs.noctalia.nixosModules.default
  ];

  programs.noctalia = {
    enable = true;
    recommendedServices.enable = true;
  };

  home-manager.users.nixos =
    { pkgs, ... }:
    {
      xdg.configFile."niri/config.kdl".source = pkgs.replaceVars ./niri.kdl {
        niriSrc = pkgs.niri.src;
      };
    };
}
