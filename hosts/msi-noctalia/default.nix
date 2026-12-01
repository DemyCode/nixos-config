{ lib, inputs, ... }:
{
  imports = [
    ../msi/system.nix
    ../../modules/nixos/home-manager.nix
    ../../modules/nixos/plasma-only-in-kde.nix
    inputs.noctalia.nixosModules.default
  ];

  programs.niri.enable = true;
  services.displayManager.defaultSession = lib.mkForce "niri";
  programs.noctalia = {
    enable = true;
    recommendedServices.enable = true;
  };

  home-manager.users.nixos =
    { pkgs, ... }:
    {
      imports = [ ../../home/desktop.nix ];

      xdg.configFile."niri/config.kdl".text = ''
        include "${pkgs.niri.src}/resources/default-config.kdl"

        prefer-no-csd
        spawn-at-startup "noctalia"

        debug {
            honor-xdg-activation-with-invalid-serial
        }

        window-rule {
            geometry-corner-radius 20
            clip-to-geometry true
        }

        window-rule {
            match app-id="dev.noctalia.Noctalia"
            open-floating true
            default-column-width { fixed 1080; }
            default-window-height { fixed 920; }
        }

        window-rule {
            background-effect {
                blur true
                xray false
            }
        }

        layer-rule {
            match namespace="^noctalia-(bar-[^\"]+|notification|dock|panel|attached-panel|osd)$"
            background-effect {
                xray false
            }
        }

        layer-rule {
            match namespace="noctalia-window-switcher"
            background-effect {
                blur true
                xray false
            }
        }

        blur {
            passes 2
            offset 3.0
            noise 0.03
            saturation 1.0
        }

        binds {
            Mod+T { spawn "kitty"; }
            Mod+Space hotkey-overlay-title="Launcher" { spawn-sh "noctalia msg panel-toggle launcher"; }
            Mod+D { spawn-sh "noctalia msg panel-toggle launcher"; }
            Mod+S hotkey-overlay-title="Control Center" { spawn-sh "noctalia msg panel-toggle control-center"; }
            Mod+Shift+Comma hotkey-overlay-title="Noctalia Settings" { spawn-sh "noctalia msg settings-toggle"; }
            Super+Alt+L hotkey-overlay-title="Lock" { spawn-sh "noctalia msg session lock"; }
            Alt+Tab { spawn-sh "noctalia msg window-switcher hold"; }
            Alt+Shift+Tab { spawn-sh "noctalia msg window-switcher hold reverse"; }
            XF86AudioRaiseVolume allow-when-locked=true { spawn-sh "noctalia msg volume-up"; }
            XF86AudioLowerVolume allow-when-locked=true { spawn-sh "noctalia msg volume-down"; }
            XF86AudioMute allow-when-locked=true { spawn-sh "noctalia msg volume-mute"; }
            XF86MonBrightnessUp allow-when-locked=true { spawn-sh "noctalia msg brightness-up"; }
            XF86MonBrightnessDown allow-when-locked=true { spawn-sh "noctalia msg brightness-down"; }
        }
      '';
    };
}
