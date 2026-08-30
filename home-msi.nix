{
  pkgs,
  inputs,
  ...
}:
{
  imports = [
    ./home-desktop.nix
    inputs.plasma-manager.homeModules.plasma-manager
  ];

  home.file.".config/hints/config.json".source = (pkgs.formats.json { }).generate "hints-config.json" {
    window_system = "plasmashell";
  };

  programs.plasma = {
    enable = true;
    overrideConfig = false;
    hotkeys.commands = {
      hints = {
        name = "Hints";
        key = "Meta+F";
        command = "hints";
      };
      hints-scroll = {
        name = "Hints scroll";
        key = "Meta+Shift+F";
        command = "hints -m scroll";
      };
    };
  };
}
