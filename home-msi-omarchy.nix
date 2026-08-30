{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:
let
  omarchyBindings =
    (import (inputs.omarchy-nix + "/modules/home-manager/hyprland/bindings.nix") {
      inherit config pkgs;
    }).wayland.windowManager.hyprland.settings;
in
{
  imports = [
    ./home-desktop.nix
    inputs.omarchy-nix.homeManagerModules.default
  ];

  programs.vscode.enable = lib.mkForce false;

  colorScheme = lib.mkForce inputs.omarchy-nix.inputs.nix-colors.colorSchemes.catppuccin-macchiato;

  wayland.windowManager.hyprland.package = lib.mkForce null;
  wayland.windowManager.hyprland.portalPackage = lib.mkForce null;

  wayland.windowManager.hyprland.settings = {
    "$terminal" = "kitty";

    bind = lib.mkForce (
      map (
        b: if lib.hasInfix "togglesplit" b then "SUPER, J, layoutmsg, togglesplit" else b
      ) omarchyBindings.bind
    );

    dwindle = lib.mkForce {
      force_split = 2;
      preserve_split = true;
    };

    gestures = lib.mkForce { };

    decoration.shadow = lib.mkForce {
      enabled = false;
      range = 30;
      render_power = 3;
      color = "rgba(00000045)";
    };

    windowrule = lib.mkForce [
      "match:class .*, suppress_event maximize"
      "match:class ^(chromium)$, tile on"
      "match:class ^(org.pulseaudio.pavucontrol|blueberry.py)$, float on"
      "match:class ^(steam)$, float on"
      "match:class ^(com.libretro.RetroArch)$, fullscreen on"
      "match:class .*, opacity 0.97 0.9"
      "match:class ^(chromium|google-chrome|google-chrome-unstable)$, match:title .*Youtube.*, opacity 1 1"
      "match:class ^(chromium|google-chrome|google-chrome-unstable)$, opacity 1 0.97"
      "match:initial_class ^(chrome-.*-Default)$, opacity 0.97 0.9"
      "match:initial_class ^(chrome-youtube.*-Default)$, opacity 1 1"
      "match:class ^(zoom|vlc|org.kde.kdenlive|com.obsproject.Studio)$, opacity 1 1"
      "match:class ^(com.libretro.RetroArch|steam)$, opacity 1 1"
      "match:class ^$, match:title ^$, match:xwayland 1, match:float 1, match:fullscreen 0, match:pin 0, no_focus on"
      "match:class (clipse), float on"
      "match:class (clipse), size 622 652"
      "match:class (clipse), stay_focused on"
    ];

    layerrule = lib.mkForce [
      "match:namespace wofi, blur on"
      "match:namespace waybar, blur on"
    ];
  };
}
