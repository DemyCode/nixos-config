{ pkgs, config, ... }:
{
  imports = [
    ../msi/system.nix
    ../../modules/nixos/home-manager.nix
  ];

  programs.hyprland.enable = true;
  services.greetd = {
    enable = true;
    useTextGreeter = true;
    settings.default_session.command = "${pkgs.tuigreet}/bin/tuigreet --time --remember --remember-session --asterisks --sessions ${config.services.displayManager.sessionData.desktops}/share/wayland-sessions";
  };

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
        cli.settings.toggles = {
          music.spotify.command = [ "spotify" ];
          communication.discord = {
            match = [ { class = "vesktop"; } ];
            command = [ "vesktop" ];
          };
          sysmon.btop.command = [
            "kitty"
            "--class"
            "btop"
            "-T"
            "btop"
            "-e"
            "btop"
          ];
        };
        settings = {
          appearance.transparency.enabled = true;
          dashboard = {
            showClockSeconds = false;
            showDashboard = true;
          };
          general = {
            apps.explorer = [ "dolphin" ];
            idle.timeouts = [
              {
                timeout = 300;
                idleAction = "lock";
              }
              {
                timeout = 600;
                idleAction = "dpms off";
                returnAction = "dpms on";
              }
            ];
          };
        };
      };

      home.packages = with pkgs; [
        btop
        cliphist
        wl-clipboard
        trash-cli
        gammastep
        hyprpicker
        pwvucontrol
        nerd-fonts.jetbrains-mono
        kdePackages.dolphin
        kdePackages.breeze
      ];

      xdg.configFile."hypr" = {
        source = "${inputs.caelestia-dots}/hypr";
        recursive = true;
      };

      xdg.configFile."caelestia/hypr-vars.lua".source = ./hypr-vars.lua;

      xdg.configFile."caelestia/hypr-user.lua".source = pkgs.replaceVars ./hypr-user.lua {
        polkitAgent = pkgs.kdePackages.polkit-kde-agent-1;
      };
    };
}
