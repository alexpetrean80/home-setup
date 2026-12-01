{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    minimal-tmux = {
      url = "github:niksingh710/minimal-tmux-status";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-darwin = {
      url = "github:LnL7/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Intel CPU/GPU + laptop defaults for theseus (Dell Latitude 5401).
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
    # NixOS as a WSL2 distro, for THESEUS.
    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL/main";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Zen is not in nixpkgs; upstream community flake tracks the beta channel.
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Declarative Plasma settings (global theme, cursors, fonts) for theseus.
    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
    # Private repo, so fetched over SSH rather than github:.
    duet = {
      url = "git+ssh://git@github.com/alexpetrean80/duet-cli";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    nix-darwin,
    home-manager,
    ...
  } @ inputs: let
    inherit (self) outputs;

    overlays = [
      # nixpkgs moved invoke to 3.x, which fabric doesn't support yet
      # (fabric/fabric#2376), so fabric is marked broken and azure-cli — which
      # hard-depends on it — refuses to evaluate. Hold invoke at the last 2.x
      # until upstream catches up. Set-wide rather than just for fabric:
      # paramiko depends on invoke too, and two invokes in azure-cli's closure
      # trip the duplicate-package check. pythonPackagesExtensions reaches
      # azure-cli's private python3.override set as well.
      (final: prev: {
        pythonPackagesExtensions =
          prev.pythonPackagesExtensions
          ++ [
            (pyFinal: pyPrev: {
              invoke = pyPrev.invoke.overridePythonAttrs {
                version = "2.2.1";
                src = pyFinal.fetchPypi {
                  pname = "invoke";
                  version = "2.2.1";
                  hash = "sha256-UVv0m0pIkyt5sCRZA0jaIvOcSULf+ZGtH7i4uuob5wc=";
                };
              };
            })
          ];
      })
    ];

    mkDarwinHost = hostname: system:
      nix-darwin.lib.darwinSystem {
        specialArgs = {inherit inputs outputs;};
        modules = [
          {
            nixpkgs = {
              hostPlatform = system;
              inherit overlays;
            };
          }
          ./hosts/${hostname}/darwin.nix
          home-manager.darwinModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            # back up pre-existing (chezmoi-written) files instead of
            # aborting when home-manager takes over a path
            home-manager.backupFileExtension = "bak";
            home-manager.extraSpecialArgs = {inherit inputs outputs;};
            home-manager.users.alexp = import ./hosts/${hostname}/homemanager.nix;
          }
        ];
      };

    # Same shape as mkDarwinHost — home-manager rides along inside the system
    # config, so one `nixos-rebuild switch` applies both halves.
    mkNixosHost = hostname: system:
      nixpkgs.lib.nixosSystem {
        specialArgs = {inherit inputs outputs;};
        modules = [
          {
            nixpkgs = {
              hostPlatform = system;
              inherit overlays;
            };
          }
          ./hosts/${hostname}/nixos.nix
          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "bak";
            home-manager.extraSpecialArgs = {inherit inputs outputs;};
            home-manager.users.alexp = import ./hosts/${hostname}/homemanager.nix;
          }
        ];
      };
  in {
    darwinConfigurations = {
      Alexs-MacBook-Pro = mkDarwinHost "dasworkmac" "aarch64-darwin";
    };

    nixosConfigurations = {
      theseus = mkNixosHost "theseus" "x86_64-linux";
      # WSL2 distro on a Windows host named THESEUS. The attr is the WSL
      # hostname, so `nixos-rebuild switch --flake .` resolves it unaided.
      THESEUS = mkNixosHost "theseus-wsl" "x86_64-linux";
    };
  };
}
