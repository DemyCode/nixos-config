{
  config,
  pkgs,
  lib,
  ...
}:
let
  kwalletrc = pkgs.writeText "kwalletrc" ''
    [Wallet]
    Enabled=false
    First Use=false
  '';

  pactl = "${pkgs.pulseaudio}/bin/pactl";

  tvAudio = pkgs.writeShellScriptBin "tv-audio" ''
    set -u
    for _ in $(${pkgs.coreutils}/bin/seq 1 60); do
      ${pactl} info >/dev/null 2>&1 && break
      ${pkgs.coreutils}/bin/sleep 2
    done
    ${pactl} set-sink-mute @DEFAULT_SINK@ 0 || true
    ${pactl} set-sink-volume @DEFAULT_SINK@ 100% || true
  '';

  bigscreenSession = pkgs.writeShellScriptBin "bigscreen-session" ''
    set -u
    export XDG_SESSION_TYPE=wayland
    export XDG_CURRENT_DESKTOP=KDE
    exec ${pkgs.kdePackages.plasma-workspace}/libexec/plasma-dbus-run-session-if-needed \
      ${pkgs.kdePackages.plasma-bigscreen}/bin/plasma-bigscreen-wayland
  '';
in
{
  imports = [
    ./hardware.nix
    ./apps.nix
    ../../modules/nixos/core.nix
    ../../modules/nixos/audio.nix
    ../../modules/nixos/bluetooth.nix
    ../../modules/nixos/locale.nix
    ../../modules/nixos/openssh.nix
  ];

  boot.loader.grub.enable = true;
  boot.loader.grub.device = "/dev/sda";
  boot.loader.timeout = 10;
  boot.kernelParams = [ "quiet" ];
  boot.kernelModules = [ "nouveau" ];
  boot.blacklistedKernelModules = [ "ast" ];
  boot.kernelPackages = pkgs.linuxPackages_6_6;

  networking.hostName = "bigscreen";

  services.xserver.xkb.layout = "us,fr";
  services.xserver.xkb.options = "grp:alt_shift_toggle";
  console.useXkbConfig = true;

  hardware.enableRedistributableFirmware = true;

  services.openssh.settings.PermitRootLogin = "prohibit-password";
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKvYHd7f0EtUlYac8iisoYdnnqW1J6HFoJddHJPtfz6t mehdi@HEL-DF-9F2PK63"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIK4KqHP17dqZURgVG7NwJ4sRoPVpmmNb3fMhGiWD529z nixos@nixos"
  ];
  networking.firewall.allowedTCPPorts = [
    22
    5354
  ];
  networking.firewall.allowedUDPPorts = [ 5353 ];

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [
      libva-vdpau-driver
      libvdpau-va-gl
    ];
  };

  services.desktopManager.plasma6.enable = true;
  environment.plasma6.excludePackages = with pkgs.kdePackages; [
    ark
    baloo-widgets
    discover
    dolphin
    dolphin-plugins
    elisa
    ffmpegthumbs
    gwenview
    kate
    khelpcenter
    konsole
    krdp
    ktexteditor
    okular
    plasma-browser-integration
    qrca
    union
  ];

  users.users.tv = {
    isNormalUser = true;
    description = "Media";
    openssh.authorizedKeys.keys = config.users.users.root.openssh.authorizedKeys.keys;
    extraGroups = [
      "wheel"
      "video"
      "render"
      "audio"
      "input"
      "networkmanager"
    ];
  };

  systemd.user.services.spotifyd = {
    description = "Spotify Connect endpoint, controlled from your phone";
    wantedBy = [ "default.target" ];
    after = [ "pipewire-pulse.service" ];
    serviceConfig = {
      ExecStart = "${pkgs.spotifyd}/bin/spotifyd --no-daemon --device-name Bigscreen --device-type tv --backend pulseaudio --zeroconf-port 5354";
      Restart = "always";
      RestartSec = 10;
    };
  };

  systemd.user.services.tv-audio = {
    description = "Unmute and set default audio sink to full volume";
    wantedBy = [ "default.target" ];
    after = [ "pipewire-pulse.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${tvAudio}/bin/tv-audio";
    };
  };

  security.pam.services.login.kwallet.enable = lib.mkForce false;
  security.pam.services.kde.kwallet.enable = lib.mkForce false;

  systemd.tmpfiles.rules = [
    "d /home/tv/.config 0755 tv users -"
    "C /home/tv/.config/kwalletrc 0644 tv users - ${kwalletrc}"
  ];

  services.greetd = {
    enable = true;
    settings.default_session = {
      command = "${bigscreenSession}/bin/bigscreen-session";
      user = "tv";
    };
  };

  systemd.services.greetd.serviceConfig = {
    Restart = lib.mkForce "always";
    RestartSec = 3;
  };

  environment.systemPackages = [
    bigscreenSession
    tvAudio
    pkgs.kdePackages.plasma-bigscreen
    pkgs.pulseaudio
    pkgs.alsa-utils
    pkgs.pciutils
    pkgs.libva-utils
  ];

  system.stateVersion = "26.05";
}
