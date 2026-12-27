{
  pkgs,
  lib,
  inputs,
  ...
}:
let
  secrets = builtins.fromTOML (builtins.readFile inputs.secrets);
  rclone = "${pkgs.rclone}/bin/rclone";
  rust-bin = inputs.rust-overlay.lib.mkRustBin { } pkgs;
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
            version = inputs.xone-src.shortRev;
            src = inputs.xone-src // {
              name = "source";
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
  nixpkgs.config.microsoftVisualStudioLicenseAccepted = true;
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
      (callPackage ../../pkgs/learnharness { src = inputs.learnharness; })
      (symlinkJoin {
        name = "prismlauncher";
        paths = [ prismlauncher ];
        nativeBuildInputs = [ makeWrapper ];
        postBuild = "wrapProgram $out/bin/prismlauncher --set __GL_THREADED_OPTIMIZATIONS 0";
      })
      (callPackage ../../pkgs/americas-launcher { src = inputs.americas-launcher-src; })
      (callPackage ../../pkgs/vodka {
        inherit rust-bin;
        src = inputs.vodka-src;
        name = "vodka";
        desktopName = "VODKA";
        program = "vodka.exe";
        launcherProgram = "vodka-launcher";
        pnpmHash = "sha256-VK0AMRrvx1mAc5OQN1TMB4GBZIAZ98DwFvudVzgaXJY=";
        app = "$HOME/.local/share/vodka-app";
        environment = "export LARP_VIEW_AGE=1";
      })
      (callPackage ../../pkgs/vodka {
        inherit rust-bin;
        src = inputs.vodka-continued-src;
        name = "vodka-continued";
        desktopName = "Vodka Continued";
        program = "vodka-continued.exe";
        launcherProgram = "vodka-continued-launcher";
        pnpmHash = "sha256-VK0AMRrvx1mAc5OQN1TMB4GBZIAZ98DwFvudVzgaXJY=";
        app = "$HOME/.local/share/vodka-continued/app";
        environment = ''
          export LARP_LINUX_DATA="$HOME/.local/share/vodka-continued/data"
          export LARP_LINUX_CACHE="$HOME/.cache/vodka-continued"
          export WINEPREFIX="$HOME/.local/share/vodka-continued/proton"
          touch "$app/vodka-portable.txt"
        '';
      })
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
      dolphin-emu
      quickemu
      ffmpeg
      (callPackage ../../pkgs/whisper-captions { })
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
