{ pkgs, inputs, ... }:
{
  imports = [
    ./core.nix
    ./bluetooth.nix
    inputs.hints.nixosModules.default
    inputs.home-manager.nixosModules.home-manager
    inputs.nix-index-database.nixosModules.nix-index
  ];
  networking.hostName = "nixos";
  programs.nix-ld.enable = true;
  users.users.nixos = {
    isNormalUser = true;
    extraGroups = [
      "networkmanager"
      "wheel"
      "docker"
    ];
  };
  nix.settings.trusted-users = [ "nixos" ];
  nix.settings.auto-optimise-store = true;
  nix.gc.options = "--delete-older-than 14d";
  virtualisation.docker.enable = true;
  systemd.coredump.settings.Coredump.MaxUse = "2G";
  system.stateVersion = "24.11";

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "bak";
    overwriteBackup = true;
    extraSpecialArgs = { inherit inputs; };
  };

  services.hints = {
    enable = false;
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
