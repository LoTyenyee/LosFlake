{
  lib,
  stdenv,
  fetchFromGitHub,
  # 在此添加构建依赖，如: cmake, pkg-config, rustPlatform, cargo, go, ...
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "REPLACE_NAME";

  # 版本号约定见根 AGENTS.md「版本号约定」：
  #   upstreamVersion —— 上游发布版本，src 的 URL/rev 由它派生，升级时改这一行；
  #   pkgRevision     —— 本地打包修订，同一上游版本需要重打包才 +1，升级上游版本时重置为 1。
  upstreamVersion = "0.1.0";
  pkgRevision = 1;
  version =
    finalAttrs.upstreamVersion
    + lib.optionalString (finalAttrs.pkgRevision > 1) "-r${toString finalAttrs.pkgRevision}";

  # 重打包官方二进制（.deb/AppImage/tarball）时改用 fetchurl + hash，
  # URL 里的版本号同样取自 finalAttrs.upstreamVersion。
  src = fetchFromGitHub {
    owner = "REPLACE_OWNER";
    repo = "REPLACE_REPO";
    rev = "v${finalAttrs.upstreamVersion}";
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
})
