{
  description = "-losFlake: a personal collection of flake-packaged software";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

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

      # ── 注册表：每收录一个软件，在此加一行 ────────────────
      # name 对应 pkgs/<path>/package.nix，且须与目录名一致，
      # 这样 `nix run github:<user>/LosFlake#<name>` 才能找到。
      packagePaths = {
        example-hello = ./pkgs/example-hello/package.nix;
        celemod = ./pkgs/celemod/package.nix;
        alma = ./pkgs/alma/package.nix;
        # foo = ./pkgs/foo/package.nix;
      };

      # alma 是专有软件（unfree license），仅对它放行；其余包不受影响
      pkgsFor =
        system:
        import nixpkgs {
          inherit system;
          config.allowUnfreePredicate = pkg: (pkg.pname or "") == "alma";
        };

      mkPackages = system: pkgs: nixpkgs.lib.mapAttrs (_: path: pkgs.callPackage path { }) packagePaths;

      mkApps =
        system: pkgs:
        nixpkgs.lib.mapAttrs (_: pkg: {
          type = "app";
          program = nixpkgs.lib.getExe pkg; # 依赖 package.nix 里的 meta.mainProgram
        }) (mkPackages system pkgs);
    in
    {
      packages = forAllSystems (system: mkPackages system (pkgsFor system));

      apps = forAllSystems (system: mkApps system (pkgsFor system));

      overlays.default =
        final: prev: nixpkgs.lib.mapAttrs (_: path: final.callPackage path { }) packagePaths;

      # `nix flake check` 时构建当前平台支持的包；`nix build .#<name>` 同理。
      # 有平台限制的包（如仅 x86_64-linux 的 celemod）在不支持的平台上不进 checks。
      checks = forAllSystems (
        system:
        nixpkgs.lib.filterAttrs (
          _: pkg: !(pkg.meta ? platforms) || builtins.elem system pkg.meta.platforms
        ) (mkPackages system (pkgsFor system))
      );

      # nixfmt-tree: 无参 `nix fmt` 时格式化整棵树（普通 nixfmt 会读空 stdin 报错）
      formatter = forAllSystems (system: (pkgsFor system).nixfmt-tree);
    };
}
