{ lib, ... }:
{
  systemd.user.services.kunifiedpush-distributor = {
    overrideStrategy = "asDropin";
    unitConfig.ConditionEnvironment = "XDG_CURRENT_DESKTOP=KDE";
    environment = lib.mkForce { };
  };

  home-manager.users.nixos.xdg.configFile."autostart/org.kde.kclockd-autostart.desktop".text = ''
    [Desktop Entry]
    Name=Clock
    Exec=kclockd
    Type=Application
    Terminal=false
    OnlyShowIn=KDE;
  '';
}
