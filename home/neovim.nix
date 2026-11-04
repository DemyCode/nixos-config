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
}
