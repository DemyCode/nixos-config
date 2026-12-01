{ lib, inputs, ... }:
{
  imports = [
    ../msi/system.nix
    ../../modules/nixos/home-manager.nix
    ../../modules/nixos/plasma-only-in-kde.nix
    inputs.dms.nixosModules.dank-material-shell
  ];

  programs.niri.enable = true;
  services.displayManager.defaultSession = lib.mkForce "niri";
  programs.dank-material-shell.enable = true;

  home-manager.users.nixos =
    { pkgs, ... }:
    {
      imports = [ ../../home/desktop.nix ];

      xdg.configFile."niri/config.kdl".text = ''
        include "${pkgs.niri.src}/resources/default-config.kdl"

        prefer-no-csd
        spawn-at-startup "dms" "run"

        binds {
            Mod+T { spawn "kitty"; }
            Mod+Space hotkey-overlay-title="Toggle Application Launcher" { spawn "dms" "ipc" "spotlight" "toggle"; }
            Mod+D { spawn "dms" "ipc" "spotlight" "toggle"; }
            Mod+N hotkey-overlay-title="Toggle Notification Center" { spawn "dms" "ipc" "notifications" "toggle"; }
            Mod+Comma hotkey-overlay-title="Toggle Settings" { spawn "dms" "ipc" "settings" "toggle"; }
            Mod+P hotkey-overlay-title="Toggle Notepad" { spawn "dms" "ipc" "notepad" "toggle"; }
            Super+Alt+L hotkey-overlay-title="Toggle Lock Screen" { spawn "dms" "ipc" "lock" "lock"; }
            Mod+X hotkey-overlay-title="Toggle Power Menu" { spawn "dms" "ipc" "powermenu" "toggle"; }
            Mod+V hotkey-overlay-title="Toggle Clipboard Manager" { spawn "dms" "ipc" "clipboard" "toggle"; }
            Mod+M hotkey-overlay-title="Toggle Process List" { spawn "dms" "ipc" "processlist" "toggle"; }
            Mod+Alt+N allow-when-locked=true hotkey-overlay-title="Toggle Night Mode" { spawn "dms" "ipc" "night" "toggle"; }
            XF86AudioRaiseVolume allow-when-locked=true { spawn "dms" "ipc" "audio" "increment" "3"; }
            XF86AudioLowerVolume allow-when-locked=true { spawn "dms" "ipc" "audio" "decrement" "3"; }
            XF86AudioMute allow-when-locked=true { spawn "dms" "ipc" "audio" "mute"; }
            XF86AudioMicMute allow-when-locked=true { spawn "dms" "ipc" "audio" "micmute"; }
            XF86MonBrightnessUp allow-when-locked=true { spawn "dms" "ipc" "brightness" "increment" "5" ""; }
            XF86MonBrightnessDown allow-when-locked=true { spawn "dms" "ipc" "brightness" "decrement" "5" ""; }
        }

        include optional=true "dms/colors.kdl"
        include optional=true "dms/layout.kdl"
        include optional=true "dms/alttab.kdl"
        include optional=true "dms/animations.kdl"
        include optional=true "dms/cursor.kdl"
        include optional=true "dms/outputs.kdl"
        include optional=true "dms/windowrules.kdl"
        include optional=true "dms/wpblur.kdl"
        include optional=true "dms/binds-next.kdl"
        include optional=true "dms/binds.kdl"
      '';
    };
}
