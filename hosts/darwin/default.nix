{ pkgs, inputs, ... }:
{
  imports = [
    ../../modules/shared/nix.nix
    inputs.home-manager.darwinModules.home-manager
  ];

  users.users.admPX-MQ4LQGK4QM.home = "/Users/admPX-MQ4LQGK4QM";
  system.stateVersion = 6;

  home-manager.useGlobalPkgs = true;
  home-manager.useUserPackages = true;
  home-manager.users.admPX-MQ4LQGK4QM = ../../home/darwin.nix;

  environment.systemPackages = with pkgs; [
    librewolf
    spotify
    slack
    notion-app
    zoom-us
    google-chrome
    vscode
  ];
}
