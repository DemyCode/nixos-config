{
  config,
  pkgs,
  lib,
  ...
}:
{
  imports = [ ./neovim.nix ];

  home.stateVersion = "24.11";
  programs.home-manager.enable = true;
  fonts.fontconfig.enable = true;

  home.packages = with pkgs; [
    terraform
    opentofu
    vscode
    uv
    trash-cli
    p7zip
    eza
    gource
    (opencode.overrideAttrs (old: {
      node_modules = old.node_modules.overrideAttrs {
        outputHash = "sha256-prx9dX7kUvs/E3zopkaPk5LXh3xJAy5sZeum/W8L7cA=";
      };
    }))
    claude-code
    rsync
    dysk
    dust
    cascadia-code
    gh
    tig
    fd
    git
    wget
    unzip
    fish
    fzf
    ripgrep
    lazygit
    delta
    git-extras
    keychain
    gcc
    ghostscript
    tectonic
    mermaid-cli
    mypy
    (wrapHelm kubernetes-helm {
      plugins = with kubernetes-helmPlugins; [
        helm-secrets
        helm-diff
        helm-s3
        helm-git
      ];
    })
  ];

  programs.nix-index = {
    enable = true;
    enableFishIntegration = true;
  };
  programs.fish.enable = true;
  programs.git = {
    enable = true;
    signing.format = null;
    settings = {
      push.autoSetupRemote = true;
      alias.diverge = "!f() { git checkout -b \"$(git branch --show-current)--$1\"; }; f";
    };
  };

  home.file.".config/lazygit/config.yml".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/nixos-config/lazygit/config.yml";

  home.sessionVariables.EDITOR = "nvim";
  home.shellAliases.ls = "eza";
}
