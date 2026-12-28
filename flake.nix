{
  inputs.nixpkgs.url = "github:nixos/nixpkgs";
  inputs.home-manager = {
    url = "github:nix-community/home-manager";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  inputs.nixos-wsl.url = "github:nix-community/NixOS-WSL";
  inputs.nix-index-database.url = "github:nix-community/nix-index-database";
  inputs.nix-index-database.inputs.nixpkgs.follows = "nixpkgs";
  inputs.nix-darwin.url = "github:nix-darwin/nix-darwin";
  inputs.nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
  inputs.plasma-manager = {
    url = "github:nix-community/plasma-manager";
    inputs.nixpkgs.follows = "nixpkgs";
    inputs.home-manager.follows = "home-manager";
  };
  inputs.hints = {
    url = "github:DemyCode/hints";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  inputs.dms.url = "github:duxlabs-dev/dux-shell";
  inputs.noctalia.url = "github:noctalia-dev/noctalia";
  inputs.caelestia-shell = {
    url = "github:caelestia-dots/shell";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  inputs.caelestia-dots = {
    url = "github:caelestia-dots/caelestia";
    flake = false;
  };
  inputs.end4-dots = {
    url = "git+https://github.com/end-4/dots-hyprland?submodules=1";
    flake = false;
  };
  inputs.illogical-flake = {
    url = "github:soymou/illogical-flake";
    inputs.nixpkgs.follows = "nixpkgs";
    inputs.dotfiles.follows = "end4-dots";
  };
  inputs.strata-src = {
    url = "github:Niko1221/Strata";
    flake = false;
  };
  inputs.learnharness = {
    url = "github:amosblomqvist/learnharness";
    flake = false;
  };
  inputs.rust-overlay = {
    url = "github:oxalica/rust-overlay";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  inputs.americas-launcher-src = {
    url = "github:isaac-btw/AmericasLauncher-linux";
    flake = false;
  };
  inputs.vodka-src = {
    url = "git+https://git.gtahub.st/github/skuza-oss--vodka";
    flake = false;
  };
  inputs.vodka-continued-src = {
    url = "git+https://git.gtahub.st/ClemEsBot1/vodka-continued";
    flake = false;
  };
  inputs.xone-src = {
    url = "github:dlundqvist/xone";
    flake = false;
  };
  inputs.google-sans-flex = {
    url = "https://raw.githubusercontent.com/google/fonts/main/ofl/googlesansflex/GoogleSansFlex%5BROND%2Copsz%2Cslnt%2Cwdth%2Cwght%5D.ttf";
    flake = false;
  };
  inputs.space-grotesk = {
    url = "https://raw.githubusercontent.com/google/fonts/main/ofl/spacegrotesk/SpaceGrotesk%5Bwght%5D.ttf";
    flake = false;
  };
  inputs.secrets = {
    url = "path:/home/nixos/secrets/secrets.toml";
    flake = false;
  };

  outputs =
    {
      nixpkgs,
      home-manager,
      nix-darwin,
      ...
    }@inputs:
    let
      pkgsFor =
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };
      nixos =
        host:
        nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          modules = [ host ];
          specialArgs = { inherit inputs; };
        };
      home =
        module:
        home-manager.lib.homeManagerConfiguration {
          pkgs = pkgsFor "x86_64-linux";
          modules = [ module ];
        };
      shell =
        system:
        let
          pkgs = pkgsFor system;
        in
        {
          default = pkgs.mkShell {
            packages = with pkgs; [
              nixd
              nixfmt
              statix
              deadnix
            ];
          };
        };
    in
    {
      nixosConfigurations = {
        bigscreen = nixos ./hosts/bigscreen;
        asus = nixos ./hosts/asus;
        msi = nixos ./hosts/msi;
        msi-dux = nixos ./hosts/msi-dux;
        msi-caelestia = nixos ./hosts/msi-caelestia;
        msi-noctalia = nixos ./hosts/msi-noctalia;
        msi-cosmic = nixos ./hosts/msi-cosmic;
        msi-illogical = nixos ./hosts/msi-illogical;
        wsl = nixos ./hosts/wsl;
      };

      homeConfigurations = {
        nixos = home ./home/wsl.nix;
        jovyan = home ./home/jovyan.nix;
        mehdibekhtaoui = home ./home/mehdibekhtaoui.nix;
      };

      packages.x86_64-linux =
        let
          pkgs = pkgsFor "x86_64-linux";
        in
        {
          strata = pkgs.callPackage ./pkgs/strata {
            src = inputs.strata-src;
            context = 131072;
            kvGrow = true;
          };
          strata-qwen4 = pkgs.callPackage ./pkgs/strata/qwen4.nix { src = inputs.strata-src; };
        };

      devShells = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-darwin" ] shell;

      darwinConfigurations."MacBook-Pro" = nix-darwin.lib.darwinSystem {
        system = "aarch64-darwin";
        pkgs = import nixpkgs {
          system = "aarch64-darwin";
          config = {
            allowUnfree = true;
            allowBroken = true;
          };
        };
        specialArgs = { inherit inputs; };
        modules = [ ./hosts/darwin ];
      };
    };
}
