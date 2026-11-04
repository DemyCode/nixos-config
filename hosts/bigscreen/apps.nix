{ pkgs, ... }:
let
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
      comment = "Jellyfin TV interface, arrow-key navigable";
      icon = "jellyfin";
      command = chromium "http://jellyfin.mehdibekhtaoui.com/web/";
    }
  ];

  closeApp = pkgs.writeShellScript "tv-close-app" ''
    ${pkgs.procps}/bin/pkill -f chromium || true
    ${pkgs.procps}/bin/pkill -f firefox || true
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
    {
      id = "77777777_7777_7777_7777_777777777777";
      desktopName = "Turn off";
      command = "${pkgs.systemd}/bin/systemctl poweroff";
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
  programs.kdeconnect.enable = true;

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

  environment.systemPackages = [
    remoteButtons
    icons
    pkgs.chromium
    pkgs.firefox
    pkgs.freetube
  ]
  ++ map desktopItem apps;
}
