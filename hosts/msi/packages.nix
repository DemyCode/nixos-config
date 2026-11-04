{ pkgs, ... }:
{
  environment.systemPackages =
    with pkgs;
    [
      jdk25
      lmstudio
      slack
      (callPackage ../../pkgs/strata {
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
      discord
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
}
