{
  config,
  pkgs,
  lib,
  ...
}:
{
  home.activation.linkNvimConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    rm -rf "${config.home.homeDirectory}/.config/nvim"
    ln -s "${config.home.homeDirectory}/nixos-config/starter" "${config.home.homeDirectory}/.config/nvim"
  '';

  xdg.configFile."nvim/init.lua" = lib.mkForce { enable = false; };

  programs.neovim = {
    enable = true;
    withRuby = false;
    withPython3 = false;
    extraPackages = with pkgs; [
      imagemagick
      tree-sitter
      gcc
      julia-bin
      nixfmt
      nixd
      statix
      marksman
      just-lsp
      rust-analyzer
      rustc
      rustfmt
      clippy
      shfmt
      stylua
      lua
      ripgrep
      fzf
      ruby
      cargo
      go
      libgccjit
      nodejs
      zulu
      luajitPackages.luarocks_bootstrap
      poetry
      (python3.withPackages (
        ps: with ps; [
          pynvim
          jupyter
          cairosvg
          pnglatex
          plotly
          kaleido
          pyperclip
          nbformat
          pillow
          ipython
          pip
          (buildPythonPackage rec {
            pname = "jupyter_client";
            version = "8.6.3";
            format = "wheel";
            src = fetchPypi {
              inherit pname version;
              sha256 = "sha256-NbOglHxKbp1Ynrl9fUzV6Q+RDucxAWEfASg3Mr1tlBk=";
            };
            doCheck = false;
          })
        ]
      ))
      docker
      mercurialFull
    ];
  };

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
    opencode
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
