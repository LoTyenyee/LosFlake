{
  description = "Standalone flake for REPLACE_NAME";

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
          REPLACE_NAME = pkgs.callPackage ./package.nix { };
          default = self.packages.${system}.REPLACE_NAME;
        }
      );

      apps = forAllSystems (system: {
        REPLACE_NAME = {
          type = "app";
          program = nixpkgs.lib.getExe self.packages.${system}.REPLACE_NAME;
        };
        default = self.apps.${system}.REPLACE_NAME;
      });
    };
}
