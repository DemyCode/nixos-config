# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{
  config,
  pkgs,
  lib,
  inputs,
  pkgs-2605,
  ...
}:
let
  secrets = builtins.fromTOML (builtins.readFile ./secrets.toml);
  strata = pkgs.callPackage ./strata.nix {
    context = 32768;
    vramReserveMib = 964;
    adaptAsync = true;
  };
  llama-cpp-rpc = (
    pkgs.llama-cpp.override {
      cudaSupport = true;
      rpcSupport = true;
      # Add any other support flags you need (e.g., vulkanSupport = false)
    }
  );
in
{
  hardware.enableRedistributableFirmware = true;
  swapDevices = [
    {
      device = "/var/lib/swapfile";
      size = 16 * 1024; # 16 GiB
    }
  ];
  imports = [
    ./hardware-configuration-msi.nix
    ./configuration.nix
  ];

  nixpkgs.overlays = [
    (final: prev: {
      cloud-hypervisor = final.callPackage ./cloud-hypervisor-package.nix { };
    })
  ];

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  # Wifi Card and ethernet
  networking.hostName = "nixos"; # Define your hostname.
  networking.networkmanager.enable = true;
  time.timeZone = "Europe/Paris";
  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "fr_FR.UTF-8";
    LC_IDENTIFICATION = "fr_FR.UTF-8";
    LC_MEASUREMENT = "fr_FR.UTF-8";
    LC_MONETARY = "fr_FR.UTF-8";
    LC_NAME = "fr_FR.UTF-8";
    LC_NUMERIC = "fr_FR.UTF-8";
    LC_PAPER = "fr_FR.UTF-8";
    LC_TELEPHONE = "fr_FR.UTF-8";
    LC_TIME = "fr_FR.UTF-8";
  };

  services.xserver.enable = true;
  services.displayManager.sddm.enable = true;
  services.displayManager.sddm.wayland.enable = true;
  services.desktopManager.plasma6.enable = true;
  # services.xserver = {
  #   enable = true;
  #   displayManager.gdm.enable = true;
  #   desktopManager.gnome.enable = true;
  # };
  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };
  services.printing.enable = true;
  services.openssh = {
    enable = true;
  };
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFQADV9Bz8wBDUpV31xw5IOv04PlEJ5x11cp/VQjx3l6 nixos@nixos"
  ];
  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  programs.steam.enable = true;
  programs.obs-studio = {
    enable = true;
    enableVirtualCamera = true;
  };

  # Nvidia setup
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.graphics.enable = true;
  hardware.bluetooth = {
    enable = true; # enables support for Bluetooth
    powerOnBoot = true; # powers up the default Bluetooth controller on boot
    settings = {
      General = {
        Privacy = "device";
        JustWorksRepairing = "always";
        Class = "0x000100";
        FastConnectable = "true";
      };
    };
  };
  hardware.xone.enable = true;
  boot.kernelPackages = pkgs.linuxPackages_latest;
  services.udev.packages = [
    (pkgs.writeTextDir "lib/udev/rules.d/70-xbox-bluetooth-hidraw.rules" ''
      KERNEL=="hidraw*", KERNELS=="*045E:*", MODE="0660", TAG+="uaccess"
    '')
  ];

  hardware.nvidia-container-toolkit.enable = true;
  hardware.nvidia = {
    modesetting.enable = true;
    powerManagement.enable = true;
    powerManagement.finegrained = false;
    open = true;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;
  };
  programs.fish.enable = true;
  environment.systemPackages = with pkgs; [
    jdk25
    # ollama-cuda
    # llama-cpp-vulkan
    # llama-cpp-cuda.packages.x86_64-linux.llama-cpp-cuda
    llama-cpp-rpc
    lmstudio
    strata
    (symlinkJoin {
      name = "prismlauncher";
      paths = [ prismlauncher ];
      nativeBuildInputs = [ makeWrapper ];
      postBuild = "wrapProgram $out/bin/prismlauncher --set __GL_THREADED_OPTIMIZATIONS 0";
    })
    # KDE
    libvirt
    kdePackages.discover # Optional: Install if you use Flatpak or fwupd firmware update sevice
    kdePackages.kcalc # Calculator
    kdePackages.kcharselect # Tool to select and copy special characters from all installed fonts
    kdePackages.kclock # Clock app
    kdePackages.kcolorchooser # A small utility to select a color
    kdePackages.kolourpaint # Easy-to-use paint program
    kdePackages.ksystemlog # KDE SystemLog Application
    kdePackages.sddm-kcm # Configuration module for SDDM
    kdiff3 # Compares and merges 2 or 3 files or directories
    kdePackages.isoimagewriter # Optional: Program to write hybrid ISO files onto USB disks
    kdePackages.partitionmanager # Optional: Manage the disk devices, partitions and file systems on your computer
    # Non-KDE graphical packages
    hardinfo2 # System information and benchmarks for Linux systems
    vlc # Cross-platform media player and streaming server
    wayland-utils # Wayland utilities
    wl-clipboard # Command-line copy/paste utilities for Wayland
    linuxKernel.packages.linux_zen.xone
    librewolf
    firefox
    wl-clipboard # Command-line copy/paste utilities for Wayland
    # Non-KDE graphical packages
    hardinfo2 # System information and benchmarks for Linux systems
    vlc # Cross-platform media player and streaming server
    wayland-utils # Wayland utilities
    pkgs-2605.signal-desktop
    # spotify
    qbittorrent
    lutris
    kitty
    discord
    cinny-desktop
    # inputs.nix-software-center.packages.${pkgs.stdenv.hostPlatform.system}.nix-software-center
    # vlc
    monero-gui
    pkgs-2605.feather
    cemu
    qemu
    quickemu
    ffmpeg
    (pkgs.makeAutostartItem {
      name = "mullvad-vpn";
      package = pkgs.mullvad-vpn;
    })
  ];
  # environment.plasma6.excludePackages = with pkgs; [
  #   kdePackages.kate
  #   kdePackages.discover # Optional: Install if you use Flatpak or fwupd firmware update sevice
  #   kdePackages.kcalc # Calculator
  #   kdePackages.kcharselect # Tool to select and copy special characters from all installed fonts
  #   kdePackages.kclock # Clock app
  #   kdePackages.kcolorchooser # A small utility to select a color
  #   kdePackages.kolourpaint # Easy-to-use paint program
  #   kdePackages.ksystemlog # KDE SystemLog Application
  #   kdePackages.sddm-kcm # Configuration module for SDDM
  # ];
  services.fwupd.enable = false;
  services.mullvad-vpn.enable = true;
  services.mullvad-vpn.gui.enable = true;
  services.cloudflare-warp.enable = true;
  systemd.services.cloudflare-warp = {
    wantedBy = lib.mkForce [ ];
    conflicts = [ "mullvad-daemon.service" ];
  };
  networking.firewall.allowedTCPPorts = [ 57621 ];
  programs.appimage.enable = true;
  programs.appimage.binfmt = true;

  # virtualisation.virtualbox.host.enable = true;
  # users.extraGroups.vboxusers.members = [ "nixos" ];
  # virtualisation.virtualbox.host.enableExtensionPack = true;
  programs.virt-manager.enable = true;

  users.groups.libvirtd.members = [ "your_username" ];

  virtualisation.libvirtd.enable = true;

  virtualisation.spiceUSBRedirection.enable = true;

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "24.11"; # Did you read the comment?
  # programs.adb.enable = true;
  users.users.nixos.extraGroups = [
    "adbusers"
    "kvm"
  ];

  services.swapspace.enable = true;

  # services.llama-cpp = {
  #   enable = true;
  #   package = llama-cpp-rpc;
  #   settings = {
  #     host = "0.0.0.0";
  #     port = 8080;
  #     hf-repo = "unsloth/Qwen3.8-27B-GGUF:UD-Q4_K_XL";
  #     ctx-size = 98304;
  #     ubatch-size = 512;
  #     parallel = 1;
  #     gpu-layers = 99;
  #     n-cpu-ffn = 99;
  #     flash-attn = "on";
  #     cache-type-k = "q8_0";
  #     cache-type-v = "q8_0";
  #     fit = "off";
  #     load-mode = "none";
  #     no-mmproj = true;
  #     temp = 1;
  #     top-k = 20;
  #     top-p = 0.95;
  #     min-p = 0;
  #     repeat-penalty = 1;
  #     presence-penalty = 0;
  #     jinja = true;
  #     reasoning-effort = "xhigh";
  #     reasoning-preserve = true;
  #   };
  # };

  systemd.services.rclone-b2-sync = {
    description = "rclone encrypted sync to Backblaze B2";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];

    script = ''
      mkdir -p /run/rclone
      PASS=$(${pkgs.rclone}/bin/rclone obscure "${secrets.RCLONE_CRYPT_PASSWORD}")
      SALT=$(${pkgs.rclone}/bin/rclone obscure "${secrets.RCLONE_CRYPT_SALT}")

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

      ${pkgs.rclone}/bin/rclone sync /home b2-crypt:home \
        --config /run/rclone/rclone-b2.conf --transfers 4 --log-level INFO
    '';

    serviceConfig = {
      Type = "oneshot";
      TimeoutStartSec = "36000";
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
}
