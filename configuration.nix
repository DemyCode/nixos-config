# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:
{
  imports = [ inputs.hints.nixosModules.default ];
  networking.hostName = "nixos"; # Define your hostname.
  networking.networkmanager.enable = true;

  programs.nix-ld.enable = true;
  nixpkgs.config.allowUnfree = true;
  # nixpkgs.overlays = [
  #   (_: prev: {
  #     openldap = prev.openldap.overrideAttrs {
  #       doCheck = !prev.stdenv.hostPlatform.isi686;
  #     };
  #   })
  # ];
  users.users.nixos = {
    isNormalUser = true;
    extraGroups = [
      "networkmanager"
      "wheel"
      "docker"
    ];
    packages = with pkgs; [
      #  thunderbird
    ];
  };
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.settings.trusted-users = [ "nixos" ];
  virtualisation.docker.enable = true;
  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;
  services.blueman.enable = true;
  nix.gc.automatic = true;
  nix.gc.options = "--delete-older-than 14d";
  nix.settings.auto-optimise-store = true;
  systemd.coredump.settings.Coredump.MaxUse = "2G";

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
}
