{ inputs, ... }:
{
  imports = [
    ../msi/system.nix
    ../../modules/nixos/niri.nix
    inputs.dms.nixosModules.dank-material-shell
  ];

  programs.dank-material-shell.enable = true;

  home-manager.users.nixos =
    { pkgs, ... }:
    {
      xdg.configFile."niri/config.kdl".source = pkgs.replaceVars ./niri.kdl {
        niriSrc = pkgs.niri.src;
      };
    };
}
