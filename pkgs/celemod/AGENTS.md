# CeleMod —— 代理维护须知

> 本文件与根 `AGENTS.md` 同为面向 AI 代理的文档，只记录本包专属信息
> （打包方式、已知问题与绕法），仓库级规则见根 `AGENTS.md`。

Celeste 的替代 Mod 管理器 —— [std-microblock/CeleMod](https://github.com/std-microblock/CeleMod)
（Tauri 2 + React + Rust）。上游源码需要 Rust nightly 与前端构建链，
本仓库当前为**官方 .deb 重打包版 v1.4.0，仅支持 x86_64-linux**
（上游 Linux 只提供 amd64 的 .deb/AppImage）。

## 安装 / 运行

在仓库根目录执行，或用远程引用：

```bash
nix run github:LoTyenyee/LosFlake#celemod
nix profile install github:LoTyenyee/LosFlake#celemod
# 本地开发：
nix build .#celemod && ./result/bin/cele-mod
```

## 首次使用：手动选择游戏目录

应用启动后如果提示"未找到游戏"，点主页的 **「手动选择游戏路径」**，
选 Steam 版 Celeste 的目录，例如：

```
/home/<用户名>/.local/share/Steam/steamapps/common/Celeste
```

选中的路径会持久化保存，重启不用重选。原因见下方已知问题 1。

## 已知问题与处理

### 1. Linux 下自动探测不到 Steam 里的游戏（上游 bug）

CeleMod 用 `game-scanner` 的 `steam::find("504230")` 探测，但该 crate 的
Linux 实现是空 stub（`get_launcher_executable` 直接返回 Err），所以在
任何 Linux 上都探测不到——与 NixOS 是否 FHS、Steam 安装是否标准都无关，
跑在 `steam-run` 里、建符号链接、改环境变量对官方二进制都没用。

绕法即上面的「首次使用：手动选择游戏目录」。
未来若切换到源码版，应在上游的 `get_celestes()` 加 Linux 兜底：
解析 `~/.local/share/Steam/steamapps/libraryfolders.vdf` 拼出游戏目录。

### 2. 安装 Everest 时 MiniInstaller 报 ICU 缺失 —— 已在包装层修复

MiniInstaller（.NET 8 程序）会 dlopen 系统 `libicu`，非 FHS 的 NixOS 上找不到
而 FailFast。`package.nix` 的包装器已统一注入 icu/openssl/zlib 的 lib 目录到
`LD_LIBRARY_PATH`（子进程继承 CeleMod 环境），并设
`DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1` 兜底——因为 nixpkgs 的 ICU 78
可能超出 .NET 8 支持的 ICU 版本范围，光给路径仍可能加载失败。

不需要装系统 dotnet：Everest 包里自带 `piton-runtime/dotnet` 运行时。

### 3. 模组界面图片显示问号 —— 已在包装层修复

WebKit 的 `<img>` 加载 https 图片需要 `glib-networking` 提供的 GTlsBackend
GIO 模块（`libgiognutls.so`），原包装没有带它，图片全挂但文字列表正常
（Rust 后端用 rustls 不受影响）。已把 `glib-networking` 加入 buildInputs，
`wrapGAppsHook3` 会把它的模块目录写进 `GIO_EXTRA_MODULES`。

同批审计还补了：GStreamer 插件（base/good/libav）供页面内媒体播放、
包装器 `PATH` 前缀补 `xdg-utils` 与 `glib` 的 bin（`xdg-open`/`gdbus`/`gsettings`）；
并移除了未被使用的 `libappindicator-gtk3`（上游无托盘功能、二进制不链接它）。

### 4. 未解决：deep-link 注册警告

启动日志有 `Failed to register deep-link schemes: No such file or directory`。
影响范围仅限浏览器点 `celemod://` 链接唤起应用的交接，不影响主流程。
原因待查（插件在 Linux 按什么文件名定位桌面文件），有进展时更新此节。

### 5. 直接拉起游戏会绕过 Steam runtime

CeleMod 点启动时是直接运行游戏目录里的 `Celeste` 二进制的，不经过 Steam。
若之后报缺库类错误，那是 Steam runtime 被绕过的问题，与本包依赖无关，
可用 `steam-run` 包裹等方式另行处理。

### 6. 其他小项

- `zenity`/`kdialog` 未打包：仅在 WebKit 初始化失败时用于弹提示，缺失时只是不弹窗、
  照常写日志。主二进制自带 WebKit 运行时，正常启动走不到那条路径。
- 字体、文件选择器后端（xdg-desktop-portal）、DBus 会话为系统级服务，由 NixOS 系统配置提供。

## 升级到新版本

改 `pkgs/celemod/package.nix` 顶部的 `version` 与 `hash` 两行即可
（上游 Release 页有官方 sha256，按 SRI 格式填入），然后同步更新本文件的版本号，
并按仓库约定跑 `nix build .#celemod` + `nix flake check` 验证。
