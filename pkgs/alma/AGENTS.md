# Alma —— 代理维护须知

> 本文件只记录本包专属信息（打包方式、已知问题与绕法），仓库级规则见根 `AGENTS.md`。

Alma 是 yetone 的 AI 助手桌面应用（官网 <https://alma.now>），上游发布仓：
<https://github.com/yetone/alma-releases>。**闭源、无 LICENSE**，只发布二进制，
本仓库为官方 .deb 重打包版，当前 **v0.4.2685**（本地修订 r1），仅支持 **x86_64-linux**
（owner 确认：暂只要 x86_64；arm64 的 deb 官方有发，日后要支持再加）。

## 安装 / 运行

```bash
nix run github:LoTyenyee/LosFlake#alma
nix profile install github:LoTyenyee/LosFlake#alma
# 本地开发：
nix build .#alma && ./result/bin/alma
```

首次运行是全新安装状态：应用自带账号/配置向导，数据放 XDG 目录，
与官方包的用户数据目录相同（同名应用）。如曾装过官方 deb，配置可能直接被读到。

## 打包说明

- 许可证：上游闭源无 LICENSE，`meta.license = lib.licenses.unfree`。为此根
  `flake.nix` 与本目录 `flake.nix` 的 `import nixpkgs` 都加了
  `config.allowUnfreePredicate`，**仅对 pname 为 `alma` 的包放行**。
  若改用 overlay 接入自己的 NixOS 配置，需在自己的 nixpkgs 配置里同样
  放行 unfree（或单包 predicate），否则求值会被 `check-meta` 拒绝。

- 方式：重打包官方 `alma-<upstreamVersion>-linux-amd64.deb`（同 celemod 路线：
  `dpkg` 解包 + `autoPatchelfHook` + `wrapGAppsHook3` + 包装器）。
- 升级：改 `package.nix` 的 `upstreamVersion` 与 `hash` 两行，并把 `pkgRevision` 重置为 1。
  hash 用 Release 页该 asset 的官方 sha256 转 SRI（`nix hash convert --hash-algo sha256 --to sri <hex>`）。
  上游更新极频繁（3000+ 个 release），追新时顺带复核下方 dlopen 清单与第 6 节的更新端点断言。
- 版本号写法见根 `AGENTS.md`「版本号约定」：`upstreamVersion` = 上游版本，`pkgRevision` 仅同一上游版本重打包时递增。
- 结构：deb 里是 `/opt/alma/alma`（83 MB 原生主程序）+ `alma-server/`
  （598 MB：Go 写的 `alma-server` 二进制、`runtime/node`、Node 依赖
  `node_modules`、web 前端资源，以及 bun/uv 等内置子工具）。主程序按自身
  路径找同目录的 `alma-server/`，所以安装时**整目录原样搬到 `$out/lib/alma`**，
  不要拆散或单独包装子二进制。

## 已知问题与处理

### 1. GUI 库是运行时 dlopen 的，autoPatchelfHook 管不到 —— 已在包装层处理

Alma 不是 Electron：主程序是 Go + mygo 框架，用 purego 运行时
`dlopen` GTK3/WebKitGTK 等库，`readelf -d` 的 NEEDED 只有 libc/dl/pthread。
审计方法：`strings <主二进制> | grep -oE 'lib[a-zA-Z0-9_.-]+\.so[^" ]*' | sort -u`。
dlopen 清单（0.4.2642 与 0.4.2685 两次审计结果完全一致，共 26 个库）：
gtk-3/gdk-3、webkit2gtk-4.1（+javascriptcoregtk-4.1）、
soup-3.0、glib/gobject/gio、cairo、pango*、atk、harfbuzz、fontconfig、
gdk_pixbuf、secret-1、asound、pulse/pulse-simple、avcodec（试 58–62）、
epoxy、X11/Xfixes/Xss、ayatana-appindicator3（托盘）、gtk-layer-shell。
对策：`package.nix` 的 `postFixup` 用 `wrapProgram` 给 `LD_LIBRARY_PATH`
塞齐这些库的 lib 目录（子进程 alma-server 一并继承）。**升级时必须重跑
上面的 strings 审计**，有新库就补进 `buildInputs` 与 `LD_LIBRARY_PATH`。

内置 Node（`alma-server/runtime/node`）和 better-sqlite3 等是正常链接的 ELF，
由 autoPatchelfHook 处理（需要 `stdenv.cc.cc.lib` 在 buildInputs 里）。注意
`node_modules` 里混有 musl 变体预编译件（`utf-8-validate.musl.node`，要
`libc.musl-x86_64.so.1`），glibc 下不会加载，已用
`autoPatchelfIgnoreMissingDeps` 忽略；升级时若又冒出新的 musl 依赖误报，
照此处理（先确认没有对应的 glibc 变体在用）。

实测（0.4.2642，干净环境启动）：主进程 `/proc/<pid>/maps` 里能看到
libgtk-3、libayatana-appindicator3、libavcodec 等已加载，`alma-server`
子进程正常拉起并建库。日志里 “main thread was blocked / frame took …”
是 mygo 的慢帧诊断输出，不是崩溃。

0.4.2685 实测（2026-12-14，退出旧实例后用本包构建启动）：Hyprland 窗口列表出现
`class: alma`，`/proc/<pid>/maps` 里 libgtk-3 / libayatana-appindicator3 / libavcodec /
libsecret / libepoxy 已加载，`alma-server/go/alma-server` 子进程正常拉起；
`strace -f -e trace=connect` 跟 95 s，连接只有 `127.0.0.1:23001`（自带服务）、
`443`（relay/analytics）与 `53`，**无任何对更新 feed / 端点的请求**，
`~/.cache/alma-native-updater` 也未新增目录。WebKit 库未出现在 maps：主界面是
mygo 原生渲染，webkit 仅在内置浏览器/网页页面时按需加载，不代表问题。

### 2. WebKit 的图片/媒体/GIO 环境变量靠包装器手动补

实际入口 `$out/bin/alma` 是 wrapProgram 生成的脚本，`wrapGAppsHook3` 不会
自动给它注入全部环境，故 `postFixup` 手动补：
`GIO_EXTRA_MODULES`（glib-networking 的 GTlsBackend —— 缺了 WebKit 的 https
资源全挂、dconf 后端）、`GDK_PIXBUF_MODULEDIR`、`GST_PLUGIN_SYSTEM_PATH`
（gst-plugins-base/good/libav，页面内视频/音频）、PATH 里的 `xdg-utils`
（xdg-open）与 glib bin（gdbus/gsettings）。

### 3. 子进程全是自带运行时，不要再加系统级依赖

alma-server 自带 Node 运行时与 bun/uv/rtk/lark-cli 等工具，全部在包内
`alma-server/` 下相对路径调用；不需要系统 nodejs/bun/uv。

### 4. 已知小问题（非打包错误）

- Wayland 全局快捷键（Ctrl+Shift+Space）：portal 要求应用已安装且桌面入口
  在 XDG_DATA_DIRS 里。从 `result/bin/alma` 直接跑（未装进 profile）时日志会
  报 `Failed to register shortcut ... An app id is required`，这是预期行为；
  用 `nix profile install` 安装后应恢复，届时复核。
- 无 secret service 时日志提示 `[safeStorage] no credential store key,
  secrets stay unencrypted` 并降级明文保存——取决于桌面会话有无
  gnome-keyring/kwallet，不是本包问题。

### 5. 桌面入口 Exec 写死了 `/opt/alma/alma` —— 已在安装时改写

deb 自带 `alma.desktop` 的 Exec 是上游 FHS 路径 `/opt/alma/alma`，原样安装后
从应用菜单/walker 启动会报 `Path "/opt/alma/alma" does not exist`（终端直跑
`alma` 命令不受影响）。`package.nix` 在 installPhase 用 sed 把 Exec 改写为
`$out/bin/alma`。升级时若上游改了桌面文件写法，复核这一行是否仍匹配。

### 6. 应用内自动检查/下载更新：默认已在打包层关闭

Linux 官方包自带一套 native 更新（非 Electron 的 electron-builder 流程）：

- 主二进制里硬编码端点 `https://updates.alma.now/n`（全包仅此一处），同目录
  `app-update.yml`（`provider: generic` / `url: 'https://updates.alma.now/'`）给 feed 基址；
- 发现新版后把**整包 .deb（约 300 MB）**下到
  `~/.cache/alma-native-updater/.alma-package.update-*/`，同时生成
  `install.sh` / `run.sh`（`dpkg -i <deb> || apt-get install -f -y`），
  在主程序退出后用提权命令（pkexec/kdesudo 等）执行；
- 在 Nix 的只读 store + 无 dpkg 环境下这条路必然失败，实际后果是**白下 300 MB**
  并在退出时尝试提权。设置里的 `general.autoDownloadUpdates` 只影响下载，检查仍会跑。

因此 `package.nix` 默认接管（`enableUpdateFeed ? false`）：

1. `installPhase` 用 `substituteInPlace` 把 `app-update.yml` 的 url 改成
   `http://127.0.0.1:9/`（本机无监听端口，检查请求立即失败）；
2. 对主二进制里的硬编码端点做**等长字节替换**
   （`https://updates.alma.now/n`（26 字节）→ `http://127.0.0.1:9/disable`），
   用 `perl -0777 -pi` 原地改写，长度不变所以不破坏 Go 的字符串头；
3. 构建期断言：端点串在二进制里恰好出现 1 次、替换后文件大小不变、
   域名计数归零——上游改良地址/换结构时**构建直接失败**，不用靠人记得复核；
4. 恢复上游行为：`alma.override { enableUpdateFeed = true; }`（两步补丁都跳过）。

已知副作用：关闭后「检查更新」菜单项也会失败（feed 与端点都指向本机），属预期；
版本升级走本仓库改 `upstreamVersion`/`hash`。若某天上游把检查逻辑挪进
`alma-server`，上面的断言会失败，届时按同样思路给对应二进制补一步。

运行时观察（0.4.2685）：启动后 95 s 内没有任何对 feed 的连接尝试，说明 Linux
构建的自动检查可能本来就受「packaged 构建」判定限制（字符串里就有
`Auto-update is only available on packaged macOS & Windows builds`），
之前的 300 MB 下载多半来自窗口里的手动「下载」；本包的补丁按下断处理，两种情形通吃。

## 验证要点（每次升级后）

```bash
nix build .#alma
ldd result/lib/alma/alma-server/runtime/node | grep "not found"  # 应为空
./result/bin/alma   # 干净环境启动到主界面（env -u LD_LIBRARY_PATH -u NIX_LD_LIBRARY_PATH，
                    # 保留显示会话变量）

# 关闭更新的补丁复核（构建期断言已保证，这里看最终产物）
grep -c updates.alma.now result/lib/alma/alma   # 应为 0
grep '^url:' result/lib/alma/app-update.yml     # 应为 http://127.0.0.1:9/
# 需要临时验上游原行为时：
# nix build --impure --expr '(builtins.getFlake (toString ./.)).packages.x86_64-linux.alma.override { enableUpdateFeed = true; }'
```

运行时确认（重启到新版本后）：`ls -la ~/.cache/alma-native-updater` 不再出现新的
`.alma-package.update-*` 目录，`release-notes.json` 的 mtime 停在改动之前。

GUI 异常时先看：`strings` 的 dlopen 清单是否与当前版本一致、包装脚本
`result/bin/alma` 里 `LD_LIBRARY_PATH` 是否含目标库、进程 `/proc/<pid>/maps`
是否加载了 libwebkit2gtk。
