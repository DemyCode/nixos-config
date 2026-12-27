{ pkgs, inputs, ... }:
{
  imports = [
    ../msi/system.nix
    ../../modules/nixos/sddm.nix
  ];

  nixpkgs.overlays = [
    (final: prev: {
      gnome-icon-theme = prev.adwaita-icon-theme;
      pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
        (pyfinal: pyprev: {
          kde-material-you-colors = pyfinal.toPythonModule final.kde-material-you-colors;
        })
      ];
    })
  ];

  programs.hyprland.enable = true;
  services.displayManager.defaultSession = "hyprland";
  services.geoclue2.enable = true;
  services.upower.enable = true;
  services.power-profiles-daemon.enable = true;
  services.gnome.gnome-keyring.enable = true;
  programs.ydotool.enable = true;
  users.users.nixos.extraGroups = [ "ydotool" ];
  xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    LIBVA_DRIVER_NAME = "nvidia";
    NVD_BACKEND = "direct";
    __GLX_VENDOR_LIBRARY_NAME = "nvidia";
  };
  hardware.graphics.extraPackages = [ pkgs.nvidia-vaapi-driver ];

  fonts.packages = with pkgs; [
    rubik
    readexpro
    twemoji-color-font
    nerd-fonts.ubuntu
    nerd-fonts.jetbrains-mono
    (runCommand "illogical-impulse-fonts" { } ''
      install -Dm444 ${inputs.google-sans-flex} $out/share/fonts/truetype/GoogleSansFlex.ttf
      install -Dm444 ${inputs.space-grotesk} $out/share/fonts/truetype/SpaceGrotesk.ttf
    '')
  ];

  home-manager.users.nixos =
    {
      config,
      lib,
      pkgs,
      inputs,
      ...
    }:
    {
      imports = [
        (import "${inputs.illogical-flake}/home-module.nix" {
          inherit config lib pkgs;
          inputs = inputs.illogical-flake.inputs // {
            quickshell.packages.${pkgs.stdenv.hostPlatform.system}.default = pkgs.quickshell;
            dotfiles = pkgs.runCommand "end4-dots" { } ''
              cp -r ${inputs.end4-dots} $out
              chmod -R u+w $out
              rm -rf $out/dots/.config/kitty $out/dots/.config/fish
            '';
          };
        })
      ];

      programs.illogical-impulse.enable = true;

      home.packages = with pkgs; [
        songrec
        yq-go
        darkly
        kdePackages.plasma-integration
        kdePackages.plasma-workspace
        kdePackages.dolphin
        kdePackages.systemsettings
      ];

      home.sessionVariables.QT_QPA_PLATFORMTHEME = lib.mkForce "kde";
      home.activation.illogicalTweaks = lib.hm.dag.entryAfter [ "copyIllogicalImpulseConfigs" ] ''
        run sed -i 's/"QT_QPA_PLATFORMTHEME", "qt6ct"/"QT_QPA_PLATFORMTHEME", "kde"/' "$HOME/.config/hypr/custom/env.lua"
        cat ${./layouts.lua} >> "$HOME/.config/hypr/custom/keybinds.lua"
      '';

      gtk.theme = {
        name = "adw-gtk3-dark";
        package = pkgs.adw-gtk3;
      };
      dconf.settings."org/gnome/desktop/interface" = {
        font-name = "Google Sans Flex Medium 11 @opsz=11,wght=500";
        color-scheme = "prefer-dark";
      };

      home.pointerCursor = {
        package = pkgs.bibata-cursors;
        name = "Bibata-Modern-Classic";
        size = 24;
        gtk.enable = true;
        hyprcursor.enable = true;
      };
    };
}
