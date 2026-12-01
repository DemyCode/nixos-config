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
    ../../modules/nixos/home-manager.nix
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

  nixpkgs.config.problems.handlers."gtk+".broken = "warn";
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

  services.displayManager.sddm.enable = true;
  services.displayManager.sddm.wayland.enable = true;
  services.desktopManager.plasma6.enable = true;
  services.printing.enable = true;

  programs.steam.enable = true;
  programs.obs-studio = {
    enable = true;
    enableVirtualCamera = true;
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
  hardware.nvidia-container-toolkit.enable = true;
  hardware.nvidia.powerManagement.enable = true;
  hardware.nvidia.package = config.boot.kernelPackages.nvidiaPackages.stable;

  services.udev.packages = [
    (pkgs.writeTextDir "lib/udev/rules.d/70-xbox-bluetooth-hidraw.rules" ''
      KERNEL=="hidraw*", KERNELS=="*045E:*", MODE="0660", TAG+="uaccess"
    '')
  ];

  services.fwupd.enable = false;
  services.mullvad-vpn.enable = true;
  services.mullvad-vpn.gui.enable = true;
  services.cloudflare-warp.enable = true;
  systemd.services.cloudflare-warp = {
    wantedBy = lib.mkForce [ ];
    conflicts = [ "mullvad-daemon.service" ];
  };
  services.swapspace.enable = true;
  services.sunshine = {
    enable = true;
    autoStart = true;
    capSysAdmin = true;
    openFirewall = true;
  };
  networking.firewall.allowedTCPPorts = [ 57621 ];

  users.groups.libvirtd.members = [ "your_username" ];
  virtualisation.libvirtd.enable = true;
  virtualisation.spiceUSBRedirection.enable = true;
  users.users.nixos.extraGroups = [
    "adbusers"
    "kvm"
  ];

  environment.systemPackages =
    with pkgs;
    [
      jdk25
      lmstudio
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
      (symlinkJoin {
        name = "prismlauncher";
        paths = [ prismlauncher ];
        nativeBuildInputs = [ makeWrapper ];
        postBuild = "wrapProgram $out/bin/prismlauncher --set __GL_THREADED_OPTIMIZATIONS 0";
      })
      libvirt
      kdiff3
      hardinfo2
      vlc
      wayland-utils
      wl-clipboard
      linuxKernel.packages.linux_zen.xone
      librewolf
      firefox
      signal-desktop
      qbittorrent
      lutris
      kitty
      vesktop
      cinny-desktop
      monero-gui
      feather
      cemu
      qemu
      quickemu
      ffmpeg
    ]
    ++ (with kdePackages; [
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
        inputs.hermes-agent.homeManagerModules.default
      ];

      programs.hermes-agent = {
        enable = true;
        desktop.enable = true;
      };

      services.hermes-agent = {
        enable = true;
        settings = {
          model = {
            default = "qwen3.8-flash-next-coder-iq1_m";
            provider = "strata";
            base_url = "http://127.0.0.1:8080/v1";
          };
          providers.strata = {
            name = "Strata";
            api = "http://127.0.0.1:8080/v1";
            transport = "chat_completions";
            default_model = "qwen3.8-flash-next-coder-iq1_m";
            models."qwen3.8-flash-next-coder-iq1_m" = { };
            discover_models = false;
            context_length = 131072;
          };
        };
        environment.HERMES_API_TIMEOUT = "1800";
      };

      home.file.".config/hints/config.json".source =
        (pkgs.formats.json { }).generate "hints-config.json"
          {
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
    };
}
