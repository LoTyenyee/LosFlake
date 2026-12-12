{
  description = "Standalone flake for example-hello (example package)";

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
          example-hello = pkgs.callPackage ./package.nix { };
          default = self.packages.${system}.example-hello;
        }
      );

      apps = forAllSystems (system: {
        example-hello = {
          type = "app";
          program = nixpkgs.lib.getExe self.packages.${system}.example-hello;
        };
        default = self.apps.${system}.example-hello;
      });
    };
}
