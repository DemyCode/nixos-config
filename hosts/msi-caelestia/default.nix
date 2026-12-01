{ lib, ... }:
{
  imports = [
    ../msi/system.nix
    ../../modules/nixos/home-manager.nix
    ../../modules/nixos/plasma-only-in-kde.nix
  ];

  programs.hyprland.enable = true;
  services.displayManager.defaultSession = lib.mkForce "hyprland";

  home-manager.users.nixos =
    { pkgs, inputs, ... }:
    {
      imports = [
        ../../home/desktop.nix
        inputs.caelestia-shell.homeManagerModules.default
      ];

      programs.caelestia = {
        enable = true;
        systemd.enable = false;
        cli.enable = true;
      };

      home.packages = with pkgs; [
        cliphist
        wl-clipboard
        trash-cli
        gammastep
        hyprpicker
        pwvucontrol
        nerd-fonts.jetbrains-mono
      ];

      xdg.configFile."hypr" = {
        source = "${inputs.caelestia-dots}/hypr";
        recursive = true;
      };

      xdg.configFile."caelestia/hypr-vars.lua".text = ''
        return {
            terminal = "kitty",
            editor = "code",
            fileExplorer = "dolphin",
            cursorTheme = "breeze_cursors",
        }
      '';

      xdg.configFile."caelestia/hypr-user.lua".text = ''
        hl.on("hyprland.start", function()
            hl.exec_cmd("${pkgs.kdePackages.polkit-kde-agent-1}/libexec/polkit-kde-authentication-agent-1")
        end)
      '';
    };
}
