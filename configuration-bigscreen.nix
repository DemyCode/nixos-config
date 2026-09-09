{
  config,
  pkgs,
  lib,
  ...
}:
let
  sshKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKvYHd7f0EtUlYac8iisoYdnnqW1J6HFoJddHJPtfz6t mehdi@HEL-DF-9F2PK63"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFQADV9Bz8wBDUpV31xw5IOv04PlEJ5x11cp/VQjx3l6 nixos@nixos"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIK4KqHP17dqZURgVG7NwJ4sRoPVpmmNb3fMhGiWD529z nixos@nixos"
  ];

  tvIcons = pkgs.runCommand "tv-icons" { } ''
    mkdir -p $out/share/icons/hicolor/scalable/apps
    for i in youtube netflix amazon jellyfin; do
      cp ${pkgs.papirus-icon-theme}/share/icons/Papirus/64x64/apps/$i.svg \
        $out/share/icons/hicolor/scalable/apps/$i.svg
    done
  '';

  tvUserAgent = "Mozilla/5.0 (SMART-TV; Linux; Tizen 6.0) AppleWebKit/537.36 (KHTML, like Gecko) Version/6.0 TV Safari/537.36";

  chromiumTv =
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
        --user-agent="${tvUserAgent}" \
        "${url}"
    ''}";

  firefoxTv =
    url:
    "${pkgs.writeShellScript "firefox-tv" ''
      export MOZ_ENABLE_WAYLAND=1
      export LIBGL_ALWAYS_SOFTWARE=1
      exec ${pkgs.firefox}/bin/firefox --kiosk "${url}"
    ''}";


  youtubeTv = pkgs.makeDesktopItem {
    name = "youtube-tv";
    desktopName = "YouTube";
    comment = "YouTube TV interface, arrow-key navigable";
    exec = chromiumTv "https://www.youtube.com/tv";
    icon = "youtube";
    categories = [ "AudioVideo" "Video" ];
  };

  netflixTv = pkgs.makeDesktopItem {
    name = "netflix-tv";
    desktopName = "Netflix";
    comment = "Netflix";
    exec = firefoxTv "https://www.netflix.com";
    icon = "netflix";
    categories = [ "AudioVideo" "Video" ];
  };

  primeTv = pkgs.makeDesktopItem {
    name = "primevideo-tv";
    desktopName = "Prime Video";
    comment = "Amazon Prime Video";
    exec = firefoxTv "https://www.primevideo.com";
    icon = "amazon";
    categories = [ "AudioVideo" "Video" ];
  };

  jellyfinWebTv = pkgs.makeDesktopItem {
    name = "jellyfin-web-tv";
    desktopName = "Jellyfin";
    comment = "Jellyfin TV interface, arrow-key navigable";
    exec = chromiumTv "http://jellyfin.mehdibekhtaoui.com/web/";
    icon = "jellyfin";
    categories = [ "AudioVideo" "Video" ];
  };

  kwalletrc = pkgs.writeText "kwalletrc" ''
    [Wallet]
    Enabled=false
    First Use=false
  '';

  tvCloseApp = pkgs.writeShellScript "tv-close-app" ''
    ${pkgs.procps}/bin/pkill -f chromium || true
    ${pkgs.procps}/bin/pkill -f firefox || true
    exit 0
  '';

  tvRemoteButtons = pkgs.writeShellScriptBin "tv-remote-buttons" ''
    set -u
    cfgdir="$HOME/.config/kdeconnect"
    [ -d "$cfgdir" ] || exit 0
    if [ -f "$cfgdir/config" ]; then
      ${pkgs.gnused}/bin/sed -i '/^customDevices=/d' "$cfgdir/config"
    fi
    cmds='{"11111111_1111_1111_1111_111111111111":{"name":"YouTube","command":"${chromiumTv "https://www.youtube.com/tv"}"},"22222222_2222_2222_2222_222222222222":{"name":"Netflix","command":"${firefoxTv "https://www.netflix.com"}"},"33333333_3333_3333_3333_333333333333":{"name":"Prime Video","command":"${firefoxTv "https://www.primevideo.com"}"},"44444444_4444_4444_4444_444444444444":{"name":"Jellyfin","command":"${chromiumTv "http://jellyfin.mehdibekhtaoui.com/web/"}"},"55555555_5555_5555_5555_555555555555":{"name":"Twitch","command":"${chromiumTv "https://www.twitch.tv"}"},"66666666_6666_6666_6666_666666666666":{"name":"Close app","command":"${tvCloseApp}"},"77777777_7777_7777_7777_777777777777":{"name":"Turn off","command":"${pkgs.systemd}/bin/systemctl poweroff"}}'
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

  tvAudio = pkgs.writeShellScriptBin "tv-audio" ''
    set -u
    for _ in $(${pkgs.coreutils}/bin/seq 1 60); do
      if ${pkgs.pulseaudio}/bin/pactl info >/dev/null 2>&1; then
        break
      fi
      ${pkgs.coreutils}/bin/sleep 2
    done
    ${pkgs.pulseaudio}/bin/pactl set-sink-mute @DEFAULT_SINK@ 0 || true
    ${pkgs.pulseaudio}/bin/pactl set-sink-volume @DEFAULT_SINK@ 100% || true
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
  imports = [ ./hardware-configuration-bigscreen.nix ];

  boot.loader.grub.enable = true;
  boot.loader.grub.device = "/dev/sda";
  boot.loader.timeout = 10;
  boot.kernelParams = [ "quiet" ];
  boot.kernelModules = [ "nouveau" ];
  boot.blacklistedKernelModules = [ "ast" ];
  boot.kernelPackages = pkgs.linuxPackages_6_6;

  networking.hostName = "bigscreen";
  networking.networkmanager.enable = true;

  time.timeZone = "Europe/Paris";
  i18n.defaultLocale = "en_US.UTF-8";

  environment.etc."firefox/policies/policies.json".text = builtins.toJSON {
    policies = {
      DisableTelemetry = true;
      DisableFirefoxStudies = true;
      OverrideFirstRunPage = "";
      OverridePostUpdatePage = "";
      DontCheckDefaultBrowser = true;
      Preferences = {
        "media.eme.enabled" = {
          Value = true;
          Status = "locked";
        };
        "media.gmp-widevinecdm.enabled" = {
          Value = true;
          Status = "locked";
        };
        "media.gmp-widevinecdm.visible" = {
          Value = true;
          Status = "locked";
        };
      };
    };
  };

  services.xserver.xkb.layout = "us,fr";
  services.xserver.xkb.options = "grp:alt_shift_toggle";
  console.useXkbConfig = true;

  nixpkgs.config.allowUnfree = true;
  hardware.enableRedistributableFirmware = true;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.gc.automatic = true;

  services.openssh = {
    enable = true;
    settings.PermitRootLogin = "prohibit-password";
  };
  users.users.root.openssh.authorizedKeys.keys = sshKeys;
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

  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;

  services.desktopManager.plasma6.enable = true;
  programs.kdeconnect.enable = true;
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
    kwin-x11
    okular
    plasma-browser-integration
    qrca
    union
  ];


  users.users.tv = {
    isNormalUser = true;
    description = "Media";
    openssh.authorizedKeys.keys = sshKeys;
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

  systemd.user.services.tv-remote-buttons = {
    description = "Populate KDE Connect Run Command buttons for paired phones";
    wantedBy = [ "default.target" ];
    after = [ "graphical-session.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${tvRemoteButtons}/bin/tv-remote-buttons";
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
    settings = {
      default_session = {
        command = "${bigscreenSession}/bin/bigscreen-session";
        user = "tv";
      };
    };
  };

  systemd.services.greetd.serviceConfig = {
    Restart = lib.mkForce "always";
    RestartSec = 3;
  };

  environment.systemPackages = [
    bigscreenSession
    tvAudio
    tvRemoteButtons
    youtubeTv
    netflixTv
    primeTv
    tvIcons
    pkgs.kdePackages.plasma-bigscreen
    jellyfinWebTv
    pkgs.freetube
    pkgs.chromium
    pkgs.firefox
    pkgs.pulseaudio
    pkgs.alsa-utils
    pkgs.pciutils
    pkgs.libva-utils
  ];

  system.stateVersion = "26.05";
}
