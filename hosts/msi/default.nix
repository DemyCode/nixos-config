{ pkgs, ... }:
{
  imports = [
    ./system.nix
    ../../modules/nixos/sddm.nix
    ../../modules/nixos/home-manager.nix
  ];
  services.desktopManager.plasma6.enable = true;
  environment.systemPackages =
    (with pkgs.kdePackages; [
      discover
      kcalc
      kcharselect
      kclock
      kcolorchooser
      kolourpaint
      ksystemlog
      sddm-kcm
      isoimagewriter
      partitionmanager
    ])
    ++ (with pkgs; [
      (
        let
          version = "0.6.3";
          release = fetchurl {
            url = "https://github.com/larp-more-better/larp-more-better/releases/download/v${version}/larp-more-better-v${version}-universal.zip";
            hash = "sha256-7uSA4KQAF+oqhSPGY4zjahHFV2eRxVl16K2dod3CQEg=";
          };
          sdk = fetchurl {
            url = "https://download.microsoft.com/download/38ab8f6d-3676-4860-ae84-3361308b9d7f/KIT_BUNDLE_WINDOWSSDK_MEDIACREATION/Installers/61d57a7a82309cd161a854a6f4619e52.cab";
            hash = "sha256-2VHx7vwFFkPtKKC6i+6AQJe7nW5+4wnVwb4E+CcsBIY=";
          };
          files = stdenvNoCC.mkDerivation {
            pname = "larp-more-better-files";
            inherit version;
            dontUnpack = true;
            nativeBuildInputs = [
              unzip
              cabextract
            ];
            installPhase = ''
              unzip -q ${release}
              mv larp-more-better-v${version}-universal $out
              mkdir $out/.defaults
              mv $out/options.ini $out/bindings.ini $out/.defaults/
              cabextract -q -L -F fil3585cb2ea5db13cc0838f8d06b5c9679 -d . ${sdk}
              echo "3e56c1a0867aa04cbca948b3664fcac5d51275865cd044a45a3fd6ce636ee914  fil3585cb2ea5db13cc0838f8d06b5c9679" | sha256sum -c
              install -m644 fil3585cb2ea5db13cc0838f8d06b5c9679 $out/bin/d3dcompiler_47.dll
            '';
          };
        in
        buildFHSEnv {
          name = "larp-more-better";
          targetPkgs =
            p: with p; [
              umu-launcher
              vulkan-loader
              bash
              coreutils
            ];
          runScript = writeShellScript "larp-more-better" ''
            app="$HOME/.local/share/larp-more-better"
            if [ "$(cat "$app/.nix-package" 2>/dev/null)" != "${files}" ]; then
              mkdir -p "$app"
              rm -rf "$app/bin/shader-replace"
              cp -rf --no-preserve=mode,ownership ${files}/. "$app/"
              cp -n "$app/.defaults/"*.ini "$app/"
              echo "${files}" > "$app/.nix-package"
            fi
            cd "$app"
            export WINEPREFIX="''${WINEPREFIX:-$HOME/.local/share/larp-more-better-prefix}"
            export GAMEID="''${GAMEID:-umu-default}"
            export PROTONPATH="''${PROTONPATH:-GE-Proton}"
            exec umu-run "$app/larp-launcher.exe" "$@"
          '';
          extraInstallCommands = ''
            install -Dm444 ${
              makeDesktopItem {
                name = "larp-more-better";
                desktopName = "larp-more-better";
                exec = "larp-more-better";
                icon = "applications-games";
                categories = [ "Game" ];
              }
            }/share/applications/larp-more-better.desktop $out/share/applications/larp-more-better.desktop
          '';
        }
      )
    ]);
  home-manager.users.nixos =
    {
      pkgs,
      inputs,
      ...
    }:
    {
      imports = [
        ../../home/desktop.nix
        inputs.plasma-manager.homeModules.plasma-manager
      ];

      home.file.".config/hints/config.json".source =
        (pkgs.formats.json { }).generate "hints-config.json"
          {
            window_system = "plasmashell";
          };

      xdg.dataFile."kwin/scripts/tilelayouts/metadata.json".text = builtins.toJSON {
        KPlugin = {
          Id = "tilelayouts";
          Name = "Tile layouts";
          Description = "Switch the custom tile layout of the current desktop with Meta+Shift+L";
          Authors = [ { Name = "nixos"; } ];
          License = "GPL";
          Version = "1.0";
          EnabledByDefault = true;
        };
        X-Plasma-API = "declarativescript";
        X-Plasma-API-Minimum-Version = "6.0";
        KPackageStructure = "KWin/Script";
      };
      xdg.dataFile."kwin/scripts/tilelayouts/contents/ui/main.qml".source = ./tilelayouts.qml;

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
        powerdevil.AC = {
          autoSuspend.action = "nothing";
          dimDisplay.enable = false;
          turnOffDisplay.idleTimeout = "never";
        };
        kscreenlocker.autoLock = false;
        configFile.kwinrc.Plugins.tilelayoutsEnabled = true;
        configFile.bluedevilglobalrc.Adapters."C8:A3:E8:25:4A:EA_powered" = {
          value = true;
          immutable = true;
        };
        shortcuts.kwin = {
          "Window Custom Quick Tile Left" = "Meta+Left";
          "Window Custom Quick Tile Right" = "Meta+Right";
          "Window Custom Quick Tile Top" = "Meta+Up";
          "Window Custom Quick Tile Bottom" = "Meta+Down";
          "Window Quick Tile Left" = "Meta+Shift+Left";
          "Window Quick Tile Right" = "Meta+Shift+Right";
          "Window Quick Tile Top" = "Meta+Shift+Up";
          "Window Quick Tile Bottom" = "Meta+Shift+Down";
          "Window to Next Screen" = [ ];
          "Window to Previous Screen" = [ ];
        };
      };
    };
}
