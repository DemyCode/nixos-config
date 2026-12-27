{
  imports = [ ./sddm.nix ];
  programs.niri.enable = true;
  services.displayManager.defaultSession = "niri";
}
