{
  inputs.nixpkgs.url = "github:nixos/nixpkgs";
  inputs.nixpkgs-2605.url = "github:nixos/nixpkgs/nixos-26.05";
  inputs.home-manager = {
    url = "github:nix-community/home-manager";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  inputs.nixos-wsl.url = "github:nix-community/NixOS-WSL";
  inputs.nix-index-database.url = "github:nix-community/nix-index-database";
  inputs.nix-index-database.inputs.nixpkgs.follows = "nixpkgs";
  # Use `github:nix-darwin/nix-darwin/nix-darwin-25.05` to use Nixpkgs 25.05.
  inputs.nix-darwin.url = "github:nix-darwin/nix-darwin";
  inputs.nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
  inputs.nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";
  inputs.plasma-manager = {
    url = "github:nix-community/plasma-manager";
    inputs.nixpkgs.follows = "nixpkgs";
    inputs.home-manager.follows = "home-manager";
  };
  inputs.caelestia-shell = {
    url = "github:caelestia-dots/shell";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  inputs.hints = {
    url = "github:DemyCode/hints";
    inputs.nixpkgs.follows = "nixpkgs";
  };
  inputs.omarchy-nix = {
    url = "github:henrysipp/omarchy-nix";
    inputs.nixpkgs.follows = "nixpkgs";
    inputs.home-manager.follows = "home-manager";
  };
  # inputs.mac-app-util.url = "github:hraban/mac-app-util";

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      nixos-wsl,
      nix-index-database,
      nix-darwin,
      # mac-app-util,
      ...
    }@inputs:
    let
      pkgs-2605 = import inputs.nixpkgs-2605 {
        system = "x86_64-linux";
        config.allowUnfree = true;
      };
      nixos-func =
        modules:
        (nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          modules = modules;
          specialArgs = { inherit inputs pkgs-2605; };
        });
      home-manager-func = home-manager-module: [
        home-manager.nixosModules.home-manager
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.users.nixos = home-manager-module;
          home-manager.backupFileExtension = "bak";
          home-manager.extraSpecialArgs = { inherit inputs pkgs-2605; };
        }
        nix-index-database.nixosModules.nix-index
      ];
      # Use this for all other targets
      # nixos-anywhere --flake .#bigscreen --generate-hardware-config nixos-generate-config ./hardware-configuration.nix <hostname>
    in
    {
      nixosConfigurations = {
        bigscreen = nixos-func [ ./configuration-bigscreen.nix ];
        asus = nixos-func ([ ./configuration-asus.nix ] ++ home-manager-func ./home-desktop.nix);
        msi = nixos-func ([ ./configuration-msi.nix ] ++ home-manager-func ./home-msi.nix);
        msi-omarchy = nixos-func (
          [ ./configuration-msi-omarchy.nix ] ++ home-manager-func ./home-msi-omarchy.nix
        );
        msi-caelestia = nixos-func (
          [ ./configuration-msi-caelestia.nix ] ++ home-manager-func ./home-msi-caelestia.nix
        );
        wsl = nixos-func (
          [
            ./configuration-wsl.nix
            nixos-wsl.nixosModules.default
          ]
          ++ home-manager-func ./home-wsl.nix
        );
      };
      homeConfigurations = {
        "nixos" = home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs {
            system = "x86_64-linux";
            config = {
              allowUnfree = true;
            };
          };
          modules = [ ./home-wsl.nix ];
        };
        "jovyan" = home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs {
            system = "x86_64-linux";
            config = {
              allowUnfree = true;
            };
          };
          modules = [ ./home-jovyan.nix ];
        };
        "mehdibekhtaoui" = home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs {
            system = "x86_64-linux";
            config = {
              allowUnfree = true;
            };
          };
          modules = [ ./home-mehdibekhtaoui.nix ];
        };
      };

      devShells =
        let
          shellFor =
            system:
            let
              pkgs = import nixpkgs {
                inherit system;
                config.allowUnfree = true;
              };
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
          x86_64-linux = shellFor "x86_64-linux";
          aarch64-darwin = shellFor "aarch64-darwin";
        };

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
        modules = [
          ./configuration-darwin.nix
          # mac-app-util.darwinModules.default
          home-manager.darwinModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.users.admPX-MQ4LQGK4QM = import ./home-darwin.nix;
            home-manager.sharedModules = [
              # mac-app-util.homeManagerModules.default
            ];
            # Optionally, use home-manager.extraSpecialArgs to pass
            # arguments to home.nix
          }
        ];
      };
    };
}
