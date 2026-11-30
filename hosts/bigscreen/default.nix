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

  kscreenlockerrc = pkgs.writeText "kscreenlockerrc" ''
    [Daemon]
    Autolock=false
    LockOnResume=false
    Timeout=0
  '';

  powerdevilrc = pkgs.writeText "powerdevilrc" ''
    [AC][Display]
    DimDisplayWhenIdle=false
    TurnOffDisplayWhenIdle=false

    [AC][SuspendAndShutdown]
    AutoSuspendAction=0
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

  userAgent = "Mozilla/5.0 (SMART-TV; Linux; Tizen 6.0) AppleWebKit/537.36 (KHTML, like Gecko) Version/6.0 TV Safari/537.36";

  chromium =
    url:
    "${pkgs.writeShellScript "chromium-tv" ''
      export LIBGL_ALWAYS_SOFTWARE=1
      exec ${pkgs.chromium}/bin/chromium \
        --ozone-platform=wayland \
        --kiosk \
        --disable-gpu \
        --enable-spatial-navigation \
        --password-store=basic \
        --no-first-run \
        --user-agent="${userAgent}" \
        "${url}"
    ''}";

  firefox =
    url:
    "${pkgs.writeShellScript "firefox-tv" ''
      export MOZ_ENABLE_WAYLAND=1
      export LIBGL_ALWAYS_SOFTWARE=1
      exec ${pkgs.firefox}/bin/firefox --kiosk "${url}"
    ''}";

  software =
    name: cmd:
    "${pkgs.writeShellScript name ''
      export LIBGL_ALWAYS_SOFTWARE=1
      export QT_QUICK_BACKEND=software
      export QTWEBENGINE_CHROMIUM_FLAGS=--disable-gpu
      exec ${cmd}
    ''}";

  apps = [
    {
      id = "11111111_1111_1111_1111_111111111111";
      name = "youtube-tv";
      desktopName = "YouTube";
      comment = "YouTube TV interface, arrow-key navigable";
      icon = "youtube";
      command = chromium "https://www.youtube.com/tv";
    }
    {
      id = "22222222_2222_2222_2222_222222222222";
      name = "netflix-tv";
      desktopName = "Netflix";
      comment = "Netflix";
      icon = "netflix";
      command = firefox "https://www.netflix.com";
    }
    {
      id = "33333333_3333_3333_3333_333333333333";
      name = "primevideo-tv";
      desktopName = "Prime Video";
      comment = "Amazon Prime Video";
      icon = "amazon";
      command = firefox "https://www.primevideo.com";
    }
    {
      id = "44444444_4444_4444_4444_444444444444";
      name = "jellyfin-web-tv";
      desktopName = "Jellyfin";
      comment = "Jellyfin Desktop in TV mode, plays through mpv";
      icon = "jellyfin";
      command = "${pkgs.writeShellScript "jellyfin-tv" ''
        export LIBGL_ALWAYS_SOFTWARE=1
        export QT_QPA_PLATFORM=xcb
        exec ${pkgs.jellyfin-desktop}/bin/jellyfin-desktop --tv --fullscreen
      ''}";
    }
    {
      id = "88888888_8888_8888_8888_888888888888";
      name = "moonlight-tv";
      desktopName = "PC Games";
      comment = "Stream games from the MSI with Moonlight";
      icon = "moonlight";
      command = software "moonlight-tv" "${pkgs.moonlight-qt}/bin/moonlight";
    }
    {
      id = "99999999_9999_9999_9999_999999999999";
      name = "freetube-tv";
      desktopName = "FreeTube";
      comment = "Ad-free YouTube with SponsorBlock";
      icon = "freetube";
      command = software "freetube-tv" "${pkgs.freetube}/bin/freetube --ozone-platform=wayland --disable-gpu";
    }
    {
      id = "77777777_7777_7777_7777_777777777777";
      name = "tv-poweroff";
      desktopName = "Turn off";
      comment = "Shut the TV box down";
      icon = "system-shutdown";
      command = "${pkgs.systemd}/bin/systemctl poweroff";
    }
  ];

  closeApp = pkgs.writeShellScript "tv-close-app" ''
    ${pkgs.procps}/bin/pkill -f chromium || true
    ${pkgs.procps}/bin/pkill -f firefox || true
    ${pkgs.procps}/bin/pkill -f jellyfin-desktop || true
    ${pkgs.procps}/bin/pkill -f moonlight || true
    ${pkgs.procps}/bin/pkill -f freetube || true
    exit 0
  '';

  buttons = apps ++ [
    {
      id = "55555555_5555_5555_5555_555555555555";
      desktopName = "Twitch";
      command = chromium "https://www.twitch.tv";
    }
    {
      id = "66666666_6666_6666_6666_666666666666";
      desktopName = "Close app";
      command = "${closeApp}";
    }
  ];

  commands = builtins.toJSON (
    builtins.listToAttrs (
      map (b: {
        name = b.id;
        value = {
          name = b.desktopName;
          inherit (b) command;
        };
      }) buttons
    )
  );

  desktopItem =
    app:
    pkgs.makeDesktopItem {
      inherit (app)
        name
        desktopName
        comment
        icon
        ;
      exec = app.command;
      categories = [
        "AudioVideo"
        "Video"
      ];
    };

  icons = pkgs.runCommand "tv-icons" { } ''
    mkdir -p $out/share/icons/hicolor/scalable/apps
    for i in ${toString (map (a: a.icon) apps)}; do
      cp ${pkgs.papirus-icon-theme}/share/icons/Papirus/64x64/apps/$i.svg \
        $out/share/icons/hicolor/scalable/apps/$i.svg
    done
  '';

  remoteButtons = pkgs.writeShellScriptBin "tv-remote-buttons" ''
    set -u
    cfgdir="$HOME/.config/kdeconnect"
    [ -d "$cfgdir" ] || exit 0
    [ -f "$cfgdir/config" ] && ${pkgs.gnused}/bin/sed -i '/^customDevices=/d' "$cfgdir/config"
    cmds='${commands}'
    n=0
    for d in "$cfgdir"/*/; do
      id=$(${pkgs.coreutils}/bin/basename "$d")
      case "$id" in
        *[!0-9a-f]* | "") continue ;;
      esac
      ${pkgs.coreutils}/bin/mkdir -p "$d/kdeconnect_runcommand"
      ${pkgs.coreutils}/bin/printf '[Plugins]\nkdeconnect_runcommandEnabled=true\n' > "$d/config"
      esc=$(printf '%s' "$cmds" | ${pkgs.gnused}/bin/sed 's/"/\\"/g')
      ${pkgs.coreutils}/bin/printf '[General]\ncommands="@ByteArray(%s)"\n' "$esc" > "$d/kdeconnect_runcommand/config"
      echo "configured device $id"
      n=$((n+1))
    done
    echo "$n device(s) configured"
    ${pkgs.procps}/bin/pkill -u "$(${pkgs.coreutils}/bin/id -un)" -f kdeconnectd || true
    for _ in $(${pkgs.coreutils}/bin/seq 1 30); do
      ${pkgs.procps}/bin/pgrep -u "$(${pkgs.coreutils}/bin/id -un)" -f kdeconnectd >/dev/null || break
      ${pkgs.coreutils}/bin/sleep 1
    done
    ${pkgs.kdePackages.kdeconnect-kde}/bin/kdeconnect-cli -l --refresh >/dev/null 2>&1 || true
    echo "kdeconnect daemon restarted so it re-reads the commands"
  '';
in
{
  imports = [
    ../../modules/nixos/hardware/common.nix
    ../../modules/nixos/core.nix
    ../../modules/nixos/audio.nix
    ../../modules/nixos/bluetooth.nix
    ../../modules/nixos/locale.nix
    ../../modules/nixos/openssh.nix
  ];

  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "ehci_pci"
    "ahci"
    "usbhid"
    "sd_mod"
    "sr_mod"
  ];
  fileSystems."/" = {
    device = "/dev/disk/by-uuid/4f6a917e-8dd2-4ba0-90b1-e2f758b0790c";
    fsType = "ext4";
  };
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;

  boot.loader.grub.enable = true;
  boot.loader.grub.device = "/dev/sda";
  boot.loader.timeout = 10;
  boot.kernelParams = [ "quiet" ];
  boot.kernelModules = [
    "kvm-intel"
    "nouveau"
  ];
  boot.blacklistedKernelModules = [ "ast" ];
  boot.kernelPackages = pkgs.linuxPackages_6_6;

  networking.hostName = "bigscreen";
  networking.networkmanager.settings.connection."ethernet.wake-on-lan" = "64";

  services.xserver.xkb.layout = "us,fr";
  services.xserver.xkb.options = "grp:alt_shift_toggle";
  console.useXkbConfig = true;

  hardware.enableRedistributableFirmware = true;

  hardware.xpadneo.enable = true;
  hardware.uinput.enable = true;
  hardware.bluetooth.settings = {
    General = {
      Privacy = "device";
      JustWorksRepairing = "always";
      Class = "0x000100";
      FastConnectable = true;
    };
    Policy.AutoEnable = true;
  };

  services.openssh.settings.PermitRootLogin = "prohibit-password";
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKvYHd7f0EtUlYac8iisoYdnnqW1J6HFoJddHJPtfz6t mehdi@HEL-DF-9F2PK63"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIK4KqHP17dqZURgVG7NwJ4sRoPVpmmNb3fMhGiWD529z nixos@nixos"
  ];
  networking.firewall.allowedTCPPorts = [
    22
    5354
    7000
    7001
    7100
  ];
  networking.firewall.allowedUDPPorts = [
    5353
    6000
    6001
    7011
  ];

  services.avahi = {
    enable = true;
    nssmdns4 = true;
    settings.publish = {
      disable-publishing = false;
      disable-user-service-publishing = false;
      publish-addresses = true;
    };
  };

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

  programs.kdeconnect.enable = true;

  services.flatpak.enable = true;

  systemd.services.flathub = {
    description = "Add Flathub, force software rendering for Flatpak apps, and keep them updated";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    startAt = "daily";
    path = [ pkgs.flatpak ];
    script = ''
      flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
      flatpak override --env=LIBGL_ALWAYS_SOFTWARE=1
      flatpak update --noninteractive --assumeyes
    '';
    serviceConfig = {
      Type = "oneshot";
      Restart = "on-failure";
      RestartSec = 60;
    };
  };

  programs.chromium = {
    enable = true;
    extensions = [
      "ddkjiahejlhfcafbddmgiahcphecmpfh"
      "mnjggcdmjocbbbhaepdhchncahnbgone"
    ];
  };

  environment.etc."firefox/policies/policies.json".text = builtins.toJSON {
    policies = {
      DisableTelemetry = true;
      DisableFirefoxStudies = true;
      OverrideFirstRunPage = "";
      OverridePostUpdatePage = "";
      DontCheckDefaultBrowser = true;
      Preferences =
        builtins.mapAttrs
          (_: _: {
            Value = true;
            Status = "locked";
          })
          {
            "media.eme.enabled" = null;
            "media.gmp-widevinecdm.enabled" = null;
            "media.gmp-widevinecdm.visible" = null;
          };
    };
  };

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
      "uinput"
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

  systemd.user.services.uxplay = {
    description = "AirPlay receiver for iPhone and Mac screen mirroring";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [
      "graphical-session.target"
      "pipewire-pulse.service"
    ];
    environment.LIBGL_ALWAYS_SOFTWARE = "1";
    serviceConfig = {
      ExecStart = "${pkgs.uxplay}/bin/uxplay -n Bigscreen -nh -p -fs -vs waylandsink";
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

  systemd.user.services.tv-remote-buttons = {
    description = "Populate KDE Connect Run Command buttons for paired phones";
    wantedBy = [ "default.target" ];
    after = [ "graphical-session.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${remoteButtons}/bin/tv-remote-buttons";
    };
  };

  security.pam.services.login.kwallet.enable = lib.mkForce false;
  security.pam.services.kde.kwallet.enable = lib.mkForce false;

  systemd.tmpfiles.rules = [
    "d /home/tv/.config 0755 tv users -"
    "C /home/tv/.config/kwalletrc 0644 tv users - ${kwalletrc}"
    "C+ /home/tv/.config/kscreenlockerrc 0644 tv users - ${kscreenlockerrc}"
    "C+ /home/tv/.config/powerdevilrc 0644 tv users - ${powerdevilrc}"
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
    remoteButtons
    icons
    pkgs.chromium
    pkgs.firefox
    pkgs.freetube
    pkgs.jellyfin-desktop
    pkgs.moonlight-qt
    pkgs.uxplay
  ]
  ++ map desktopItem apps
  ++ [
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
