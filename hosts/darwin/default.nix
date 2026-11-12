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
  home-manager.users.admPX-MQ4LQGK4QM =
    { config, pkgs, ... }:
    {
      imports = [ ../../home/base.nix ];
      home.username = "admPX-MQ4LQGK4QM";
      home.homeDirectory = "/Users/admPX-MQ4LQGK4QM";
      home.packages = with pkgs; [
        kitty
        podman
      ];
      programs.vscode.enable = true;
      home.file.".config/kitty/kitty.conf".source =
        config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/nixos-config/kitty/mac-kitty.conf";
    };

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
