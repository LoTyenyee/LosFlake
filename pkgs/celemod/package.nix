# CeleMod — Celeste 的替代 Mod 管理器（Tauri 2 + React）
# 上游: https://github.com/std-microblock/CeleMod
#
# 第一版为重打包官方 .deb（amd64），不是源码构建：
# 上游源码需要 Rust nightly（#![feature(try_blocks)]）、pnpm 前端构建
# 与 Cargo 依赖，源码版成本明显更高，留待以后切换（细节见同目录 AGENTS.md）。
# 升级版本时只需改 version 与 hash（Release 页有官方 sha256）。
#
# 已知问题（上游 bug，与 NixOS 无关）：Linux 版自动探测不到 Steam 里的游戏。
# CeleMod 用 game-scanner 的 steam::find()，而该 crate 的 Linux 实现是空 stub
# （get_launcher_executable 直接 Err），所以任何 Linux 上都探测不到。
# 解决：启动后在主页点「手动选择游戏路径」，选 Steam 库里的 Celeste 目录
# （如 ~/.local/share/Steam/steamapps/common/Celeste），应用会持久化保存。
# 做源码版时应给 get_celestes() 加 Linux Steam 路径兜底解析。
#
# 已知问题 2：装 Everest 时 MiniInstaller（.NET 8 程序）会 dlopen 系统 libicu，
# 非 FHS 的 NixOS 上找不到而 FailFast。对策（见 postFixup）：
# 包装器统一注入 icu 的 lib 目录到 LD_LIBRARY_PATH（子进程继承 CeleMod 环境），
# 并设 DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1 兜底——因为 nixpkgs 的 ICU 78
# 可能超出 .NET 8 支持的 ICU 版本范围，光给路径仍可能加载失败。
#
# 已知问题 3：模组界面图片（WebKit <img> 的 https 加载）全部显示破图"?"。
# Rust 后端自己用 rustls 请求 API 不受影响，但 WebKit/libsoup 的 HTTPS 需要
# glib-networking 提供的 GTlsBackend GIO 模块（libgiognutls.so），缺了它
# libsoup 根本无法 TLS 握手。必须加进 buildInputs，wrapGAppsHook3 会把它的
# lib/gio/modules 放进包装脚本的 GIO_EXTRA_MODULES。
#
# 依赖审计（2026-12，逐项核对过二进制 NEEDED / dlopen 字符串 / 上游源码里的
# 子进程调用）：CeleMod 主二进制所需库已全覆盖；但还有两类运行时缺口一并补上：
#  (a) WebKit 媒体：mod 介绍里的视频/iframe 播放需要 GStreamer 插件模块，
#      补 gst-plugins-base/good + gst-libav，wrapGAppsHook3 会写 GST_PLUGIN_SYSTEM_PATH。
#  (b) 子进程：包装器 LD_LIBRARY_PATH 再带上 openssl/zlib 的 lib
#      （Everest 的 piton 自带 .NET 运行时会 dlopen libssl.so.3 / libz.so.1），
#      PATH 再带上 xdg-utils 与 glib 的 bin（xdg-open / gdbus / gsettings）。
# 不需要系统 dotnet：Everest 包里自带 piton-runtime/dotnet。
# 不需要 libappindicator-gtk3：无托盘功能，二进制也不链接它（已删）。
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  wrapGAppsHook3,
  makeWrapper,
  dpkg,
  icu,
  # 二进制运行时依赖（对应 .deb 二进制的 NEEDED 库）
  webkitgtk_4_1,
  gtk3,
  glib,
  libsoup_3,
  cairo,
  pango,
  dbus,
  gdk-pixbuf,
  librsvg,
  glib-networking, # 提供 GTlsBackend（libgiognutls.so），WebKit 加载 https 图片必需
  gst_all_1, # WebKit 媒体播放插件（见头部审计注释）
  openssl,
  zlib,
  xdg-utils, # 给包装器 PATH 补 xdg-open（CeleMod 用它开浏览器/文件夹）
}:

stdenv.mkDerivation rec {
  pname = "celemod";
  version = "1.4.0";

  src = fetchurl {
    url = "https://github.com/std-microblock/CeleMod/releases/download/v${version}/CeleMod_${version}_amd64.deb";
    hash = "sha256-YpnGdsbkq4z8caBDb3F2s3qV03UnoMf+khC3Cm5621Q=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    wrapGAppsHook3
    makeWrapper
    dpkg
  ];

  buildInputs = [
    webkitgtk_4_1
    gtk3
    glib
    libsoup_3
    cairo
    pango
    dbus
    gdk-pixbuf
    librsvg
    glib-networking
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
    gst_all_1.gst-libav
  ];

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x $src .
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 usr/bin/cele-mod $out/bin/cele-mod
    install -Dm644 usr/share/applications/CeleMod.desktop $out/share/applications/cele-mod.desktop
    install -Dm644 usr/share/icons/hicolor/128x128/apps/cele-mod.png \
      $out/share/icons/hicolor/128x128/apps/cele-mod.png
    runHook postInstall
  '';

  # postFixup 在 wrapGAppsHook3 的包装（fixupPhase）之后执行，
  # 此时 $out/bin/cele-mod 已是包装脚本，wrapProgram 再包一层即可。
  postFixup = ''
    wrapProgram $out/bin/cele-mod \
      --set DOTNET_SYSTEM_GLOBALIZATION_INVARIANT 1 \
      --prefix LD_LIBRARY_PATH : "${lib.getLib icu}/lib:${lib.getLib openssl}/lib:${lib.getLib zlib}/lib" \
      --prefix PATH : "${xdg-utils}/bin:${lib.getBin glib}/bin"
  '';

  meta = {
    description = "An alternative mod manager for Celeste";
    homepage = "https://github.com/std-microblock/CeleMod";
    license = lib.licenses.gpl3Only;
    mainProgram = "cele-mod";
    platforms = [ "x86_64-linux" ];
  };
}
