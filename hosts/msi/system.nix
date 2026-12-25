{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:
let
  secrets = builtins.fromTOML (builtins.readFile inputs.secrets);
  rclone = "${pkgs.rclone}/bin/rclone";
in
{
  imports = [
    ../../modules/nixos/hardware/amd.nix
    ../../modules/nixos/workstation.nix
    ../../modules/nixos/locale.nix
    ../../modules/nixos/openssh.nix
  ];

  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "ahci"
    "usb_storage"
    "usbhid"
    "sd_mod"
  ];
  fileSystems."/" = {
    device = "/dev/disk/by-uuid/88a22c74-e2d3-4e02-ab95-5211a3e407eb";
    fsType = "ext4";
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/3B56-768E";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };
  swapDevices = [
    {
      device = "/var/lib/swapfile";
      size = 16 * 1024;
    }
  ];

  hardware.enableRedistributableFirmware = true;

  i18n.extraLocaleSettings = lib.genAttrs [
    "LC_ADDRESS"
    "LC_IDENTIFICATION"
    "LC_MEASUREMENT"
    "LC_MONETARY"
    "LC_NAME"
    "LC_NUMERIC"
    "LC_PAPER"
    "LC_TELEPHONE"
    "LC_TIME"
  ] (_: "fr_FR.UTF-8");

  services.printing.enable = true;

  programs.steam.enable = true;
  programs.obs-studio = {
    enable = true;
    enableVirtualCamera = true;
  };
  programs.gpu-screen-recorder = {
    enable = true;
    ui.enable = true;
  };
  programs.fish.enable = true;
  programs.appimage.enable = true;
  programs.appimage.binfmt = true;
  programs.virt-manager.enable = true;

  hardware.bluetooth.settings.General = {
    Privacy = "device";
    JustWorksRepairing = "always";
    Class = "0x000100";
    FastConnectable = "true";
  };
  hardware.xone.enable = true;
  nixpkgs.overlays = [
    (final: prev: {
      linuxPackages_latest = prev.linuxPackages_latest.extend (
        _: lprev: {
          xone = lprev.xone.overrideAttrs {
            version = "0.6.0";
            src = final.fetchFromGitHub {
              owner = "dlundqvist";
              repo = "xone";
              tag = "v0.6.0";
              hash = "sha256-arvxHaUL+yWB49eBUOlB4JUhpAFCTSdx5QsLqLl7VkY=";
            };
          };
        }
      );
    })
  ];
  hardware.nvidia-container-toolkit.enable = true;
  hardware.nvidia.powerManagement.enable = true;

  services.udev.packages = [
    (pkgs.writeTextDir "lib/udev/rules.d/70-xbox-bluetooth-hidraw.rules" ''
      KERNEL=="hidraw*", KERNELS=="*045E:*", MODE="0660", TAG+="uaccess"
    '')
  ];

  nixpkgs.config.cudaCapabilities = [ "12.0" ];
  services.pipewire.extraConfig.pipewire."90-interview-desktop-audio" = {
    "context.modules" = [
      {
        name = "libpipewire-module-loopback";
        args = {
          "node.description" = "Interview Desktop Audio";
          "capture.props" = {
            "node.name" = "interview_desktop_capture";
            "stream.capture.sink" = true;
            "node.passive" = true;
          };
          "playback.props" = {
            "node.name" = "interview_desktop_audio";
            "node.description" = "Interview Desktop Audio";
            "media.class" = "Audio/Source";
            "priority.session" = 0;
          };
        };
      }
    ];
  };

  services.fwupd.enable = false;
  services.mullvad-vpn.enable = true;
  services.mullvad-vpn.gui.enable = true;
  services.swapspace.enable = true;
  networking.firewall.allowedTCPPorts = [ 57621 ];

  users.groups.libvirtd.members = [ "nixos" ];
  virtualisation.libvirtd.enable = true;
  virtualisation.spiceUSBRedirection.enable = true;
  users.users.nixos.extraGroups = [ "kvm" ];

  environment.systemPackages =
    with pkgs;
    [
      jdk25
      slack
      (buildNpmPackage {
        pname = "learnharness";
        version = "0-unstable-${inputs.learnharness.shortRev}";
        src = inputs.learnharness;
        npmDeps = importNpmLock { npmRoot = inputs.learnharness; };
        npmConfigHook = importNpmLock.npmConfigHook;
        nativeBuildInputs = [
          makeWrapper
          copyDesktopItems
        ];
        env = {
          ELECTRON_SKIP_BINARY_DOWNLOAD = 1;
          NEXT_TELEMETRY_DISABLED = 1;
        };
        postPatch = ''
          substituteInPlace tsconfig.json \
            --replace-fail '"node_modules",' '"node_modules", "plugins", "tests",'
          mkdir -p app/fonts
          cp ${jetbrains-mono}/share/fonts/truetype/JetBrainsMono\[wght\].ttf app/fonts/jetbrains-mono.ttf
          cp ${source-sans}/share/fonts/truetype/SourceSans3VF-Upright.ttf app/fonts/source-sans-3.ttf
          substituteInPlace app/layout.tsx \
            --replace-fail 'import { JetBrains_Mono, Source_Sans_3 } from "next/font/google";' \
                           'import localFont from "next/font/local";' \
            --replace-fail 'JetBrains_Mono({ subsets: ["latin"], variable: "--font-jetbrains" })' \
                           'localFont({ src: "./fonts/jetbrains-mono.ttf", variable: "--font-jetbrains", weight: "100 800", display: "swap" })' \
            --replace-fail 'Source_Sans_3({ subsets: ["latin"], variable: "--font-sans3" })' \
                           'localFont({ src: "./fonts/source-sans-3.ttf", variable: "--font-sans3", weight: "200 900", display: "swap" })'
        '';
        preBuild = lib.concatMapStrings (
          id:
          let
            root = "${inputs.learnharness}/plugins/${id}";
            package = lib.importJSON "${root}/package.json";
            lock = lib.importJSON "${root}/package-lock.json";
            modules = importNpmLock.buildNodeModules {
              inherit nodejs;
              package = package // {
                devDependencies = removeAttrs package.devDependencies [ "learnharness-plugin-api" ];
              };
              packageLock = lock // {
                packages =
                  removeAttrs lock.packages [
                    ".sdk"
                    "node_modules/learnharness-plugin-api"
                  ]
                  // {
                    "" = lock.packages."" // {
                      devDependencies = removeAttrs lock.packages."".devDependencies [ "learnharness-plugin-api" ];
                    };
                  };
              };
            };
          in
          ''
            cp -r --no-preserve=ownership ${modules}/node_modules plugins/${id}/node_modules
            chmod -R u+w plugins/${id}/node_modules
          ''
        ) (lib.importJSON "${inputs.learnharness}/core-plugins.json");
        postBuild = "node scripts/build-server.mjs";
        installPhase = ''
          runHook preInstall
          app=$out/share/learnharness
          mkdir -p $app/resources/server
          cp -r electron package.json node_modules $app/
          cp -r .next/standalone $app/resources/server/standalone
          cp electron/server-title-guard.cjs $app/resources/
          substituteInPlace $app/electron/main.cjs \
            --replace-fail 'process.resourcesPath' "\"$app/resources\""
          makeWrapper ${lib.getExe electron_44} $out/bin/learnharness \
            --add-flags $app \
            --set NODE_ENV production
          install -Dm444 build/icon.png $out/share/icons/hicolor/512x512/apps/learnharness.png
          runHook postInstall
        '';
        desktopItems = [
          (makeDesktopItem {
            name = "learnharness";
            desktopName = "LearnHarness";
            exec = "learnharness %U";
            icon = "learnharness";
            categories = [ "Education" ];
            startupWMClass = "learnharness";
          })
        ];
        meta.mainProgram = "learnharness";
      })
      (callPackage ../../pkgs/strata {
        src = inputs.strata-src;
        context = 131072;
        kvGrow = true;
      })
      (callPackage ../../pkgs/strata/qwen4.nix {
        src = inputs.strata-src;
      })
      (symlinkJoin {
        name = "prismlauncher";
        paths = [ prismlauncher ];
        nativeBuildInputs = [ makeWrapper ];
        postBuild = "wrapProgram $out/bin/prismlauncher --set __GL_THREADED_OPTIMIZATIONS 0";
      })
      (
        let
          pname = "americas-launcher";
          version = "0.1.7";
          src = fetchurl {
            url = "https://github.com/isaac-btw/AmericasLauncher-linux/releases/download/v${version}/AmericasLauncher-v${version}-linux-x64.AppImage";
            hash = "sha256-E6NsYuiZRrQqGwHHmk6AEb6NZmsAXOabTlWOZ1MsOss=";
          };
          contents = appimageTools.extract { inherit pname version src; };
        in
        appimageTools.wrapType2 {
          inherit pname version src;
          extraPkgs =
            p: with p; [
              git
              clang
              (runCommand "clang-cl" { } ''
                mkdir -p $out/bin
                ln -s ${llvmPackages.clang-unwrapped}/bin/clang-cl $out/bin/clang-cl
              '')
              lld
              llvm
              rustup
              umu-launcher
              winetricks
              python3
              vulkan-loader
              icu
              openssl
            ];
          extraInstallCommands = ''
            install -Dm444 ${contents}/americas-launcher.desktop $out/share/applications/americas-launcher.desktop
            substituteInPlace $out/share/applications/americas-launcher.desktop \
              --replace-fail 'Exec=AmericasLauncher' 'Exec=americas-launcher'
            install -Dm444 ${contents}/americas-launcher.png $out/share/icons/hicolor/256x256/apps/americas-launcher.png
          '';
        }
      )
      (
        let
          version = "0.7.7";
          release = fetchurl {
            url = "https://git.gtahub.st/skuza/vodka/releases/download/v${version}/vodka-win64.zip";
            hash = "sha256-M63vm/EnOWE3pAh25v8OrlnaZcqVdFxhIkI02xCWGXE=";
          };
          sdk = fetchurl {
            url = "https://download.microsoft.com/download/38ab8f6d-3676-4860-ae84-3361308b9d7f/KIT_BUNDLE_WINDOWSSDK_MEDIACREATION/Installers/61d57a7a82309cd161a854a6f4619e52.cab";
            hash = "sha256-2VHx7vwFFkPtKKC6i+6AQJe7nW5+4wnVwb4E+CcsBIY=";
          };
          launcher = rustPlatform.buildRustPackage {
            pname = "vodka-launcher";
            inherit version;
            src = inputs.vodka-src;
            cargoRoot = "launcher/src-tauri";
            buildAndTestSubdir = "launcher/src-tauri";
            cargoLock.lockFile = "${inputs.vodka-src}/launcher/src-tauri/Cargo.lock";
            postPatch = ''
              sed -i '/^storeDir:/d' launcher/pnpm-workspace.yaml
              substituteInPlace launcher/src-tauri/src/pcsetup.rs \
                --replace-fail 0fa6e8f72eff21e413135767c7817a0e5c7a4218c5299b8c17e45dd4eca0fbd5 7a4e5a2b98977793435c6bea07a83c7c9da75c30f432205cad1fa90f8831c6d1
            '';
            pnpmRoot = "launcher";
            pnpmDeps = fetchPnpmDeps {
              pname = "vodka-launcher";
              inherit version;
              src = inputs.vodka-src;
              postPatch = ''
                sed -i '/^storeDir:/d' launcher/pnpm-workspace.yaml
                cd launcher
              '';
              pnpm = pnpm_10;
              fetcherVersion = 5;
              hash = "sha256-VK0AMRrvx1mAc5OQN1TMB4GBZIAZ98DwFvudVzgaXJY=";
            };
            nativeBuildInputs = [
              nodejs
              pnpmConfigHook
              pnpm_10
              pkg-config
            ];
            buildInputs = [
              webkitgtk_4_1
              libsoup_3
              gtk3
              glib-networking
              openssl
            ];
            env = {
              OPENSSL_NO_VENDOR = 1;
              VODKA_SOURCE_COMMIT = "v${version}";
            };
            preBuild = "pnpm --dir launcher build";
            doCheck = false;
          };
          files = stdenvNoCC.mkDerivation {
            pname = "vodka-files";
            inherit version;
            dontUnpack = true;
            nativeBuildInputs = [
              unzip
              cabextract
            ];
            installPhase = ''
              mkdir -p $out
              unzip -q ${release} -d $out
              rm -rf $out/vodka-launcher.exe $out/scripts
              install -m644 ${inputs.vodka-core} $out/vodka.exe
              cabextract -q -L -F fil3585cb2ea5db13cc0838f8d06b5c9679 -d . ${sdk}
              echo "3e56c1a0867aa04cbca948b3664fcac5d51275865cd044a45a3fd6ce636ee914  fil3585cb2ea5db13cc0838f8d06b5c9679" | sha256sum -c
              install -m644 fil3585cb2ea5db13cc0838f8d06b5c9679 $out/d3dcompiler_47.dll
              install -m755 ${launcher}/bin/larp-launcher $out/vodka-launcher
            '';
          };
        in
        buildFHSEnv {
          name = "vodka";
          targetPkgs =
            p: with p; [
              umu-launcher
              vulkan-tools
              vulkan-loader
              bash
              coreutils
              findutils
              gnugrep
              gnused
              gawk
              which
            ];
          profile = ''
            export XDG_DATA_DIRS="${gsettings-desktop-schemas}/share/gsettings-schemas/${gsettings-desktop-schemas.name}:${gtk3}/share/gsettings-schemas/${gtk3.name}:''${XDG_DATA_DIRS:-/usr/share}"
            export GIO_EXTRA_MODULES="${glib-networking}/lib/gio/modules"
            export WEBKIT_DISABLE_DMABUF_RENDERER=1
            export LARP_VIEW_AGE=1
            export __GL_SHADER_DISK_CACHE_SIZE=12884901888
            export __GL_SHADER_DISK_CACHE_SKIP_CLEANUP=1
          '';
          runScript = writeShellScript "vodka" ''
            app="$HOME/.local/share/vodka-app"
            if [ "$(cat "$app/.nix-package" 2>/dev/null)" != "${files}" ]; then
              mkdir -p "$app"
              rm -rf "$app/linux" "$app/shader-replace" "$app/licenses"
              cp -rf --no-preserve=mode,ownership ${files}/. "$app/"
              chmod +x "$app/vodka-launcher" "$app"/linux/*.sh
              echo "${files}" > "$app/.nix-package"
            fi
            exec "$app/vodka-launcher" "$@"
          '';
          extraInstallCommands = ''
            install -Dm444 ${inputs.vodka-src}/launcher/src-tauri/icons/icon.png $out/share/icons/hicolor/256x256/apps/vodka.png
            install -Dm444 ${
              makeDesktopItem {
                name = "vodka";
                desktopName = "VODKA";
                exec = "vodka";
                icon = "vodka";
                categories = [ "Game" ];
                startupWMClass = "vodka-launcher";
              }
            }/share/applications/vodka.desktop $out/share/applications/vodka.desktop
          '';
        }
      )
      kdiff3
      hardinfo2
      vlc
      wayland-utils
      wl-clipboard
      firefox
      signal-desktop
      qbittorrent
      lutris
      kitty
      vesktop
      cinny-desktop
      feather
      cemu
      quickemu
      ffmpeg
      (
        let
          whisper = whisper-cpp.override { cudaSupport = true; };
          ui = stdenvNoCC.mkDerivation {
            name = "whisper-captions-ui";
            dontUnpack = true;
            nativeBuildInputs = [
              wrapGAppsHook4
              gobject-introspection
            ];
            buildInputs = [
              gtk4
              gtk4-layer-shell
              (python3.withPackages (p: [
                p.pygobject3
                p.pycairo
              ]))
            ];
            src = replaceVars ./whisper-captions-ui.py {
              whisperStream = "${whisper}/bin/whisper-stream";
              pwRecord = "${pipewire}/bin/pw-record";
            };
            installPhase = ''
              install -Dm755 $src $out/bin/whisper-captions-ui
            '';
            preFixup = ''
              gappsWrapperArgs+=(--set LD_PRELOAD ${gtk4-layer-shell}/lib/libgtk4-layer-shell.so)
            '';
          };
          toggle = writeShellApplication {
            name = "whisper-captions";
            runtimeInputs = [
              whisper
              ui
              curl
              gnused
              procps
              util-linux
            ];
            text = ''
              if pkill -f "whisper-stream -m .*ggml-large-v3-turbo"; then
                exit 0
              fi

              model="$HOME/.local/share/whisper/ggml-large-v3-turbo.bin"
              if [ ! -f "$model" ]; then
                mkdir -p "$(dirname "$model")"
                curl -L --fail -o "$model.part" https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo.bin
                mv "$model.part" "$model"
              fi

              source="''${1:-Interview Desktop Audio}"
              id=$( { whisper-stream -m /dev/null 2>&1 || true; } | sed -n "s/.*#\([0-9]*\): '$source'.*/\1/p")
              if [ -z "$id" ]; then
                echo "Audio source '$source' not found" >&2
                exit 1
              fi

              setsid -f whisper-captions-ui "$model" "$id"
            '';
          };
        in
        symlinkJoin {
          name = "whisper-captions";
          paths = [
            toggle
            (makeDesktopItem {
              name = "whisper-captions";
              desktopName = "Whisper Captions";
              comment = "Live captions of desktop audio";
              exec = "whisper-captions";
              icon = "media-record";
              categories = [ "AudioVideo" ];
            })
          ];
        }
      )
    ]
    ++ map makeAutostartItem [
      {
        name = "mullvad-vpn";
        package = mullvad-vpn;
      }
      {
        name = "org.qbittorrent.qBittorrent";
        package = qbittorrent;
      }
    ];

  systemd.services.rclone-b2-sync = {
    description = "rclone encrypted sync to Backblaze B2";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];

    script = ''
      touch /var/lib/rclone-b2-sync/pending
      mkdir -p /run/rclone
      PASS=$(${rclone} obscure "${secrets.RCLONE_CRYPT_PASSWORD}")
      SALT=$(${rclone} obscure "${secrets.RCLONE_CRYPT_SALT}")

      cat > /run/rclone/rclone-b2.conf <<RCLONEEOF
      [b2]
      type = b2
      account = ${secrets.B2_ACCOUNT_ID}
      key = ${secrets.B2_ACCOUNT_KEY}

      [b2-crypt]
      type = crypt
      remote = b2:msi-backup-5d841ca7-4eac-455d-9f12-8ab57a33eb36
      filename_encryption = standard
      directory_name_encryption = true
      password = $PASS
      password2 = $SALT
      RCLONEEOF

      chmod 600 /run/rclone/rclone-b2.conf

      ${rclone} sync /home b2-crypt:home \
        --config /run/rclone/rclone-b2.conf --transfers 4 --log-level INFO

      rm -f /var/lib/rclone-b2-sync/pending
    '';

    unitConfig = {
      StartLimitIntervalSec = "1d";
      StartLimitBurst = 3;
    };

    serviceConfig = {
      Type = "oneshot";
      TimeoutStartSec = "36000";
      StateDirectory = "rclone-b2-sync";
      Restart = "on-failure";
      RestartSec = "30min";
    };
    restartIfChanged = false;
    stopIfChanged = false;
  };

  systemd.timers.rclone-b2-sync = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "weekly";
      Persistent = true;
    };
  };

  systemd.timers.rclone-b2-sync-resume = {
    wantedBy = [ "timers.target" ];
    unitConfig.ConditionPathExists = "/var/lib/rclone-b2-sync/pending";
    timerConfig = {
      OnBootSec = "5min";
      Unit = "rclone-b2-sync.service";
    };
  };
}
