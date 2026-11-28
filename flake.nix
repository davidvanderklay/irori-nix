{
  description = "Nix flake for the Irori game launcher";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      packages = forAllSystems (
        system:
        let
          irori = nixpkgs.legacyPackages.${system}.callPackage ./package.nix { };
        in
        {
          inherit irori;
          default = irori;
        }
      );

      checks = forAllSystems (system: {
        irori = self.packages.${system}.default;
      });
    };
}
