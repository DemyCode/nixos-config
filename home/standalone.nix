{
  imports = [ ./linux.nix ];
  home.sessionVariables.PATH = "$HOME/.nix-profile/bin:$PATH";
}
