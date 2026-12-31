{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:nixos/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    preservation.url = "github:nix-community/preservation";
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nur = {
      url = "github:nix-community/NUR";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    ani-cli.url = "path:./pkgs/ani-cli";
    mpv-subversive.url = "path:./pkgs/mpv-subversive";
    vii = {
      url = "github:jim-ww/vii";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nihongo = {
      url = "github:jim-ww/nihongo";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    charshare = {
      url = "github:jim-ww/charshare";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    itpec-sensei = {
      url = "github:jim-ww/itpec-sensei";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    gtr = {
      url = "github:jim-ww/gtr";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    anitui = {
      url = "github:jim-ww/anitui";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    kage = {
      url = "github:jim-ww/kage";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    bdraw = {
      url = "github:jim-ww/bdraw";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    todo = {
      url = "github:jim-ww/todo";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    alda-player = {
      url = "github:jim-ww/alda-player";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    kpass = {
      url = "github:jim-ww/kpass";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    shiraberu = {
      url = "github:jim-ww/shiraberu";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    jj-guard = {
      url = "github:jim-ww/jj-guard";
      flake = false;
    };
    promptus = {
      url = "github:jim-ww/promptus";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    ytgo = {
      url = "github:jim-ww/ytgo";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  outputs =
    {
      self,
      nixpkgs,
      nur,
      home-manager,
      stylix,
      sops-nix,
      ...
    }@inputs:
    let
      user = "jim";
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      revision = {
        system.configurationRevision = self.rev or self.dirtyRev or null;
      };
      stablePkgs = inputs.nixpkgs-stable.legacyPackages.${system};
      mainArgs = {
        inherit
          inputs
          system
          self
          ;
      };
      commonModules = [
        revision
        ./prefs.nix
        ./modules/firewall.nix
        ./modules/pipewire.nix
        ./modules/stylix.nix
        ./modules/japanese.nix
        ./modules/user.nix
        ./modules/sops.nix
        ./modules/tlp.nix
        ./modules/games.nix
        ./modules/vpn.nix
        ./modules/dns.nix
        ./modules/xdg.nix
        ./modules/ollama.nix
        ./modules/podman.nix
        ./modules/rclone.nix
        ./modules/mpv.nix
        ./modules/bash.nix
        ./modules/nix.nix
        ./modules/wayland/dwl
        ./home.nix
        nur.modules.nixos.default
        stylix.nixosModules.stylix
        sops-nix.nixosModules.sops
        {
          packages =
            map (n: inputs.${n}.packages.${system}.default) [
              "nihongo"
              "itpec-sensei"
              "gtr"
              "anitui"
              "bdraw"
              "todo"
              "ytgo"
            ]
            ++ [
              (pkgs.callPackage ./pkgs/retoswap.nix { })
              inputs.charshare.packages.${system}.tui
            ]
            ++ [
              stablePkgs.electrum
              stablePkgs.anki # unstable anki fails: uv can't resolve meteorjson offline
            ];
        }
        home-manager.nixosModules.home-manager
        {
          home-manager = {
            useGlobalPkgs = true;
            useUserPackages = true;
            backupFileExtension = "backup";
            extraSpecialArgs = { inherit inputs; };
          };
          nixpkgs.overlays = [
            nur.overlays.default
            inputs.ani-cli.overlays.default
            inputs.mpv-subversive.overlays.default
            inputs.alda-player.overlays.default
            (final: prev: {
              # unrar-wrapper pulls unar -> gnustep-base, which fails to build
              facetimehd-calibration = prev.facetimehd-calibration.override {
                unrar-wrapper = final.unrar;
              };
            })
          ];
        }
      ];
      mainModules = [
        ./hosts/nixos/configuration.nix
        ./hosts/nixos/hardware-config.nix
        ./hosts/nixos/disko.nix
        ./hosts/nixos/impermanence.nix
        inputs.disko.nixosModules.disko
        inputs.preservation.nixosModules.default
        inputs.nix-index-database.nixosModules.nix-index
        { programs.nix-index-database.comma.enable = true; }
      ]
      ++ commonModules;

      mainSystem = nixpkgs.lib.nixosSystem {
        specialArgs = mainArgs;
        modules = mainModules;
      };
    in
    {
      packages.${system} = {
        dwl = mainSystem.config.system.build.dwl-portable;
        iso = self.nixosConfigurations.iso.config.system.build.isoImage;
        iso-minimal = self.nixosConfigurations.iso-minimal.config.system.build.isoImage;
        boomer-iso = self.nixosConfigurations.boomer-iso.config.system.build.isoImage;
        install-usb = import ./pkgs/installer.nix {
          inherit pkgs;
          lib = nixpkgs.lib;
          name = "install-usb";
          target = self.nixosConfigurations.portable.config;
          usbOnly = true;
          symlinkDevice = true;
        };
      };

      formatter.${system} = pkgs.nixfmt;

      nixosConfigurations.iso = nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit
            inputs
            system
            self
            ;
        };
        modules = [
          (
            { modulesPath, ... }:
            {
              imports = [ "${modulesPath}/installer/cd-dvd/installation-cd-base.nix" ];
            }
          )
          { nixpkgs.hostPlatform = system; }
          ./hosts/nixos/configuration.nix
          ./hosts/nixos/iso.nix
        ]
        ++ commonModules;
      };

      nixosConfigurations.iso-minimal = nixpkgs.lib.nixosSystem {
        modules = [
          (
            { modulesPath, ... }:
            {
              imports = [ "${modulesPath}/installer/cd-dvd/installation-cd-minimal.nix" ];
            }
          )
          { nixpkgs.hostPlatform = system; }
          revision
          ./hosts/minimal/configuration.nix
        ];
      };

      nixosConfigurations.minimal = nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs system; };
        modules = [
          inputs.disko.nixosModules.disko
          inputs.preservation.nixosModules.default
          ./hosts/nixos/hardware-config.nix
          ./hosts/nixos/disko.nix
          ./hosts/nixos/impermanence.nix
          ./hosts/minimal/configuration.nix
          revision
          {
            options.user = nixpkgs.lib.mkOption { type = nixpkgs.lib.types.str; };
            config.user = user;
          }
        ];
      };

      nixosConfigurations.portable = nixpkgs.lib.nixosSystem {
        specialArgs = mainArgs // {
          installTarget = mainSystem.config;
        };
        modules = [
          inputs.disko.nixosModules.disko
          inputs.preservation.nixosModules.default
          ./hosts/nixos/configuration.nix
          ./hosts/nixos/impermanence.nix
          ./hosts/portable/hardware.nix
          ./hosts/nixos/disko.nix
          ./hosts/portable/install-system.nix
        ]
        ++ commonModules;
      };

      nixosConfigurations.boomer = nixpkgs.lib.nixosSystem {
        modules = [
          inputs.disko.nixosModules.disko
          revision
          ./hosts/boomer/configuration.nix
          ./hosts/boomer/disko.nix
          ./hosts/boomer/deploy.nix
        ];
      };

      nixosConfigurations.boomer-iso = nixpkgs.lib.nixosSystem {
        specialArgs = { inherit self; };
        modules = [
          (
            { modulesPath, ... }:
            {
              imports = [ "${modulesPath}/installer/cd-dvd/installation-cd-base.nix" ];
            }
          )
          revision
          ./hosts/boomer/configuration.nix
          ./hosts/boomer/iso.nix
          ./hosts/boomer/deploy.nix
        ];
      };

      nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
        specialArgs = mainArgs;
        modules = mainModules ++ [
          { environment.systemPackages = [ self.packages.${system}.install-usb ]; }
        ];
      };
    };
}
