# Alma — AI 助手桌面应用（原生 Go GUI + 内置 Node 服务端）
# 上游: https://github.com/yetone/alma-releases （官网 https://alma.now ）
#
# 打包方式：重打包官方 .deb（linux-amd64），不是源码构建——上游只发布二进制，
#         仓库无源码、无 LICENSE（闭源），见 pkgs/alma/AGENTS.md。
# 当前版本见下方 version；升级只需改 version 与 hash
# （Release 页每个 asset 都附官方 sha256，可直接转成 SRI 使用）。
# 注：上游版本更新极频繁（已 3000+ 个 release），以本文件锁定的版本为准。
#
# 与一般 Electron 应用不同，Alma 的 GUI 是原生 Go 程序（mygo 框架），通过
# purego 在运行时 dlopen GTK3/WebKitGTK 等库，主二进制的 NEEDED 只有 libc，
# 因此 autoPatchelfHook 覆盖不到 GUI 库——必须在包装器里给 LD_LIBRARY_PATH
# （见 postFixup 对照的 dlopen 清单）。内置的 Node 运行时
# （lib/alma/alma-server/runtime/node）与 better-sqlite3 等原生模块是正常
# 链接的 ELF，由 autoPatchelfHook 处理。
# 主程序按自身可执行文件位置查找同目录的 alma-server/ 子目录，所以
# 安装时保持 deb 的原始布局原样搬到 $out/lib/alma，不要拆散。
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  wrapGAppsHook3,
  makeWrapper,
  dpkg,
  # 运行时 dlopen 的库（strings <主二进制> 审计，见 postFixup 的 LD_LIBRARY_PATH）
  gtk3,
  webkitgtk_4_1,
  libsoup_3,
  glib,
  cairo,
  pango,
  atk,
  harfbuzz,
  fontconfig,
  gdk-pixbuf,
  librsvg,
  libsecret, # 主二进制 dlopen libsecret-1.so.0（密钥环）
  alsa-lib, # dlopen libasound.so.2（音频）
  libpulseaudio, # dlopen libpulse.so.0 / libpulse-simple.so.0（音频）
  ffmpeg, # dlopen libavcodec.so.58-62（录屏/视频）
  libepoxy, # dlopen libepoxy.so.0（OpenGL）
  libX11,
  libXfixes,
  libXScrnSaver, # dlopen libXss.so.1
  libayatana-appindicator, # dlopen libayatana-appindicator3.so.1（托盘图标）
  gtk-layer-shell, # dlopen libgtk-layer-shell.so.0
  # GIO 模块（经 wrapGAppsHook3 / 包装器进入 GIO_EXTRA_MODULES）
  glib-networking, # GTlsBackend：WebKit 加载 https 资源必需
  dconf, # dconf settings backend
  gst_all_1, # WebKit 媒体插件（GST_PLUGIN_SYSTEM_PATH）
  xdg-utils, # 子进程用的 xdg-open
}:

stdenv.mkDerivation rec {
  pname = "alma";
  version = "0.4.2642";

  src = fetchurl {
    url = "https://github.com/yetone/alma-releases/releases/download/v${version}/alma-${version}-linux-amd64.deb";
    hash = "sha256-0an/4FuqFMZsDh6Zio64OnJ8Xf9YCgKkqcZCIxkMXIE="; # 官方 sha256 d1a9ffe0…c81 转 SRI
  };

  nativeBuildInputs = [
    autoPatchelfHook
    wrapGAppsHook3
    makeWrapper
    dpkg
  ];

  buildInputs = [
    stdenv.cc.cc.lib # 内置 node / 原生模块的 libstdc++/libc 等 NEEDED
    gtk3
    webkitgtk_4_1
    libsoup_3
    glib
    cairo
    pango
    atk
    harfbuzz
    fontconfig
    gdk-pixbuf
    librsvg
    libsecret
    alsa-lib
    libpulseaudio
    ffmpeg
    libepoxy
    libX11
    libXfixes
    libXScrnSaver
    libayatana-appindicator
    gtk-layer-shell
    glib-networking
    dconf
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
    gst_all_1.gst-libav
  ];

  # node_modules 里混有 musl 变体的 .node 预编译件（utf-8-validate.musl.node），
  # 本机是 glibc，运行时不会加载它，忽略其 musl libc 依赖即可
  autoPatchelfIgnoreMissingDeps = [ "libc.musl-x86_64.so.1" ];

  unpackPhase = ''
    runHook preUnpack
    dpkg-deb -x $src .
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall
    # 保持 deb 原始布局：主程序与 alma-server/ 子目录相对位置不能拆散
    mkdir -p $out/lib $out/bin
    cp -r opt/alma $out/lib/alma
    chmod +x $out/lib/alma/alma
    ln -s $out/lib/alma/alma $out/bin/alma
    install -Dm644 usr/share/applications/alma.desktop \
      $out/share/applications/alma.desktop
    # deb 自带桌面文件的 Exec 写死了 /opt/alma/alma，装到 store 后不存在，
    # 必须改写为本包的实际路径，否则从应用菜单启动会报 Path does not exist
    sed -i "s|/opt/alma/alma|$out/bin/alma|" $out/share/applications/alma.desktop
    install -Dm644 usr/share/icons/hicolor/512x512/apps/alma.png \
      $out/share/icons/hicolor/512x512/apps/alma.png
    runHook postInstall
  '';

  # 主二进制用 purego dlopen 上述 GUI 库，autoPatchelfHook 管不到，
  # 包装器统一给 LD_LIBRARY_PATH（子进程 alma-server / 内置工具继承）。
  # 同时手动补 wrapGAppsHook3 风格的环境变量，因为实际入口是
  # $out/lib/alma/alma 而非被 wrapGAppsHook3 直接包裹的 $out/bin/alma：
  # GIO_EXTRA_MODULES（glib-networking + dconf）、GDK_PIXBUF_MODULEDIR、
  # GST_PLUGIN_SYSTEM_PATH、PATH 里的 xdg-open/glib 工具。
  postFixup = ''
    wrapProgram $out/bin/alma \
      --prefix LD_LIBRARY_PATH : "${
        lib.makeLibraryPath [
          gtk3
          webkitgtk_4_1
          libsoup_3
          glib
          cairo
          pango
          atk
          harfbuzz
          fontconfig
          gdk-pixbuf
          librsvg
          libsecret
          alsa-lib
          libpulseaudio
          ffmpeg
          libepoxy
          libX11
          libXfixes
          libXScrnSaver
          libayatana-appindicator
          gtk-layer-shell
        ]
      }" \
      --prefix GIO_EXTRA_MODULES : "${glib-networking}/lib/gio/modules:${dconf}/lib/gio/modules" \
      --set GDK_PIXBUF_MODULEDIR "${gdk-pixbuf}/lib/gdk-pixbuf-2.0/2.10.0/loaders" \
      --prefix GST_PLUGIN_SYSTEM_PATH : "${gst_all_1.gst-plugins-base}/lib/gstreamer-1.0:${gst_all_1.gst-plugins-good}/lib/gstreamer-1.0:${gst_all_1.gst-libav}/lib/gstreamer-1.0" \
      --prefix PATH : "${xdg-utils}/bin:${lib.getBin glib}/bin"
  '';

  meta = {
    description = "Alma — AI assistant desktop app";
    homepage = "https://alma.now";
    license = lib.licenses.unfree; # 上游闭源、无 LICENSE 文件
    mainProgram = "alma";
    platforms = [ "x86_64-linux" ];
  };
}
