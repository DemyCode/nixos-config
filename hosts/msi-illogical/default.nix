{ pkgs, ... }:
let
  googleFonts = "https://raw.githubusercontent.com/google/fonts/5026800714d07231937d92eb4cceabf06e05d74e/ofl";
  googleSansFlex = pkgs.fetchurl {
    name = "GoogleSansFlex.ttf";
    url = "${googleFonts}/googlesansflex/GoogleSansFlex%5BROND%2Copsz%2Cslnt%2Cwdth%2Cwght%5D.ttf";
    sha256 = "1fkp79wc5k0f5gwik0y9rq47q2p448mx9klkqn55wzc5k03pgb59";
  };
  spaceGrotesk = pkgs.fetchurl {
    name = "SpaceGrotesk.ttf";
    url = "${googleFonts}/spacegrotesk/SpaceGrotesk%5Bwght%5D.ttf";
    sha256 = "0wlzszxzq3wp6mjh7rv363m1lkzh3rskfh8z1xf6yhwkzkhnvbdc";
  };
  layoutsLua = pkgs.writeText "illogical-layouts.lua" ''

    local layouts = {
        { name = "Main 2/3", config = { general = { layout = "master" }, master = { orientation = "left", mfact = 0.66 } } },
        { name = "Centered", config = { general = { layout = "master" }, master = { orientation = "center", mfact = 0.5 } } },
        { name = "Scrolling", config = { general = { layout = "scrolling" } } },
        { name = "Dwindle", config = { general = { layout = "dwindle" } } },
    }
    local currentLayout = 1

    hl.config({
        master = { new_status = "slave", slave_count_for_center_master = 2, center_master_fallback = "left" },
        scrolling = { column_width = 0.5, explicit_column_widths = "0.333, 0.5, 0.667, 1.0" },
    })
    hl.config(layouts[currentLayout].config)

    local function cycleLayout(step)
        currentLayout = (currentLayout - 1 + step) % #layouts + 1
        hl.config(layouts[currentLayout].config)
        hl.notification.create({ text = "Layout: " .. layouts[currentLayout].name, timeout = 1500 })
    end

    local function resizeMain(sign)
        local layout = hl.get_config("general.layout")
        if layout == "master" then
            hl.dispatch(hl.dsp.layout("mfact " .. sign .. "0.05"))
        elseif layout == "scrolling" then
            hl.dispatch(hl.dsp.layout("colresize " .. sign .. "conf"))
        else
            hl.dispatch(hl.dsp.layout("splitratio " .. sign .. "0.1"))
        end
    end

    hl.unbind("SUPER + Semicolon")
    hl.unbind("SUPER + Apostrophe")
    hl.bind("SUPER + CTRL + Space", function() cycleLayout(1) end, { description = "Window: Next layout" })
    hl.bind("SUPER + CTRL + SHIFT + Space", function() cycleLayout(-1) end, { description = "Window: Previous layout" })
    hl.bind("SUPER + Semicolon", function() resizeMain("-") end, { repeating = true, description = "Window: Shrink main area / column" })
    hl.bind("SUPER + Apostrophe", function() resizeMain("+") end, { repeating = true, description = "Window: Grow main area / column" })
    hl.bind("SUPER + Backslash", hl.dsp.layout("swapwithmaster"), { description = "Window: Swap with main" })
  '';
in
{
  imports = [
    ../msi/system.nix
    ../../modules/nixos/sddm.nix
    ../../modules/nixos/home-manager.nix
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
      install -Dm444 ${googleSansFlex} $out/share/fonts/truetype/GoogleSansFlex.ttf
      install -Dm444 ${spaceGrotesk} $out/share/fonts/truetype/SpaceGrotesk.ttf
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
        ../../home/desktop.nix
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
        cat ${layoutsLua} >> "$HOME/.config/hypr/custom/keybinds.lua"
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
