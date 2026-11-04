{ pkgs, inputs, ... }:
{
  imports = [ inputs.hints.nixosModules.default ];
  services.hints = {
    enable = true;
    users = [ "nixos" ];
    package = inputs.hints.packages.${pkgs.stdenv.hostPlatform.system}.hints.overrideAttrs (old: {
      makeWrapperArgs = builtins.filter (a: a != "\${gappsWrapperArgs[@]}") old.makeWrapperArgs;
      preFixup = (old.preFixup or "") + ''
        makeWrapperArgs+=("''${gappsWrapperArgs[@]}")
      '';
      postPatch = old.postPatch + ''
        substituteInPlace hints/window_systems/plasmashell.py \
          --replace-fail 'comm = "kwin_wayland"' 'comm = "plasma-kwin_wayland.service"' \
          --replace-fail '"journalctl _COMM="' '"journalctl --user _SYSTEMD_USER_UNIT="'
      '';
    });
  };
}
