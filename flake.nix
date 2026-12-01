{
  outputs = {self, ...} @ args: let
    inputs = (import ./.tack) {
      overrides = args.tackOverrides or {};
      flakeInputs = args;
    };
    inherit (inputs) nixpkgs nix-darwin home-manager;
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
