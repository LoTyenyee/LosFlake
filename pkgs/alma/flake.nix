{
  description = "Standalone flake for alma";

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
      # alma 是专有软件（unfree license），仅对它放行
      pkgsFor =
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfreePredicate = pkg: (pkg.pname or "") == "alma";
        };
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = pkgsFor system;
        in
        {
          alma = pkgs.callPackage ./package.nix { };
          default = self.packages.${system}.alma;
        }
      );

      apps = forAllSystems (system: {
        alma = {
          type = "app";
          program = nixpkgs.lib.getExe self.packages.${system}.alma;
        };
        default = self.apps.${system}.alma;
      });
    };
}
