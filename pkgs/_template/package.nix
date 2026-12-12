{
  lib,
  stdenv,
  fetchFromGitHub,
  # 在此添加构建依赖，如: cmake, pkg-config, rustPlatform, cargo, go, ...
}:

stdenv.mkDerivation rec {
  pname = "REPLACE_NAME";
  version = "0.1.0";

  src = fetchFromGitHub {
    owner = "REPLACE_OWNER";
    repo = "REPLACE_REPO";
    rev = "v${version}";
    hash = "sha256-AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="; # 用 nix-prefetch-url / `nix flake check` 的报错提示填充
  };

  # buildInputs = [ ];
  # nativeBuildInputs = [ ];

  # installPhase = ''
  #   install -Dm755 REPLACE_BIN $out/bin/REPLACE_NAME
  # '';

  meta = {
    description = "REPLACE_DESCRIPTION";
    homepage = "https://github.com/REPLACE_OWNER/REPLACE_REPO";
    license = lib.licenses.mit; # 按上游 LICENSE 修改
    mainProgram = "REPLACE_NAME";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
}
