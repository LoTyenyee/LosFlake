{
  description = "Standalone flake for CeleMod (Celeste mod manager)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
      pkgsFor = system: import nixpkgs { inherit system; };
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = pkgsFor system;
        in
        {
          celemod = pkgs.callPackage ./package.nix { };
          default = self.packages.${system}.celemod;
        }
      );

      apps = forAllSystems (system: {
        celemod = {
          type = "app";
          program = nixpkgs.lib.getExe self.packages.${system}.celemod;
        };
        default = self.apps.${system}.celemod;
      });
    };
}
