# AGENTS.md — LosFlake 仓库指南（给 AI 代理）

这是一个个人维护的 flake 软件合辑仓库：一个总仓库收录多个各自 flake
化的软件，根目录本身即总 flake（`github:LoTyenyee/LosFlake`）。
本文件只写**仓库级流程与规则**，供代理动手前阅读；单个软件的具体信息
不写在这里，按下方文档分工归档。本仓库没有独立测试套件、typecheck 或
lint 命令——构建 + `nix flake check` + 实际运行即验证（见验证命令）。

## 文档分工（先分清写到哪里）

| 文件 | 面向 | 写什么 |
| --- | --- | --- |
| `README.md`（根） | 人 | 仓库整体介绍、收录索引、通用安装/开发方式 |
| `AGENTS.md`（根，本文件） | AI 代理 | 仓库级流程与规则：目录约定、加包/升级流程、打包规范、审计清单、验证命令 |
| `pkgs/<name>/AGENTS.md` | AI 代理 | **单个软件的专属信息**：上游链接、打包方式、版本、已知问题与绕法、使用注意事项 |
| `pkgs/<name>/package.nix` 头部注释 | 维护者 | 与打包实现紧密相关的怪癖（为什么这样写、升级时改哪里） |

原则：根文档不写任何单个包的细节；发现某包的问题，先写进它的
`pkgs/<name>/AGENTS.md`（必要时同步一份简短注释到其 `package.nix` 头部），
只有上升为仓库级规律的经验才泛化后写进本文件。

## Setup 前提

- 已安装 Nix 且启用 flakes：`experimental-features = nix-command flakes`
  （见根 `README.md` 的安装/使用一节）；本仓库无其他语言工具链的全局前提，
  具体工具链随各包的 `package.nix` 声明。

## 目录结构

```
flake.nix / flake.lock          # 总入口：packagePaths 注册表聚合所有包
pkgs/
  _template/{package.nix,flake.nix,AGENTS.md}  # 新包模板，不参与构建（CI 跳过）
  <name>/package.nix            # 打包文件（callPackage 风格）
  <name>/flake.nix              # 独立子 flake，可单独安装（?dir=pkgs/<name>）
  <name>/flake.lock             # 子 flake 的 lock，必须提交（与根 lock 同步）
  <name>/AGENTS.md              # 该软件的说明与已知问题（给代理看，见文档分工）
scripts/new-pkg.sh              # 从模板新建包：./scripts/new-pkg.sh <name>
.github/workflows/ci.yml        # push 到 main / PR 时 check（根 + 各子 flake）
```

## 架构（根 flake 如何聚合各包）

- 唯一注册表是根 `flake.nix` 的 `packagePaths`：`name = ./pkgs/<name>/package.nix;`，
  name 必须与目录名、子 flake 的 package 名一致，否则 `nix run .#<name>` 找不到。
- 根 flake 对四系统（x86_64/aarch64 × linux/darwin）都用 `pkgs.callPackage` 构建
  注册表里全部包，产出 `packages`、`apps`（靠 `lib.getExe` + `meta.mainProgram`）、
  `overlays.default`（用 overlay 的 `final.callPackage`）三份镜像。
- `checks` 会按 `meta.platforms` 过滤当前系统不支持的包；但子 flake 没有这层
  过滤——平台受限的包在别的系统上单独装可能直接构建失败，这是已知现状、非 bug。
- 每个子目录的 `flake.nix` 是独立可安装入口（额外提供 `default` package/app），
  与根 flake 共用同一份 `package.nix`；改打包逻辑只改 `package.nix` 一处。
- `formatter` 为 `nixfmt-tree`（所以无参 `nix fmt` 格式化整棵树；普通 nixfmt 会读空 stdin 报错）。
- unfree 包（如 `alma`，`meta.license = lib.licenses.unfree`）：根 `flake.nix` 的
  `pkgsFor` 用 `config.allowUnfreePredicate = pkg: (pkg.pname or "") == "<name>"`
  只对该 pname 放行，该包子 `flake.nix` 里也要同样加（`_template/flake.nix` 默认没有）；
  新增 unfree 包时两处同步改。用户经 overlay 接入时，其自己 nixpkgs 配置也需同样放行。
- 现有包：`example-hello`（`writeShellScriptBin` 示例，验证结构用，可删）、
  `celemod`、`alma`（均为官方 .deb 重打包，细节只看各自 `pkgs/<name>/AGENTS.md`）。

## 接新包前先确认（缺哪项先问所有者，不要猜）

1. 上游：repo / Release 页链接、要固定的版本、许可证（决定 `meta.license`）。
2. 产物形态：源码构建还是官方二进制（.deb/AppImage/tarball）？源码构建需要哪些
   工具链（Rust/Go/Node…）与网络访问策略（本仓库无 vendoring 先例，先确认）。
3. 平台与架构：上游产物覆盖哪些 arch/OS → 决定 `meta.platforms`，宁缺勿假装支持。
4. 入口：可执行文件名（`meta.mainProgram`）、是否 GUI、是否需要桌面文件/图标。
5. 运行时依赖：GUI/WebKit/.NET/dlopen 子进程等见下方审计清单，动手时逐项过。

## 铁律

1. **新建文件先 `git add`**：Nix 的 git flake 只看已跟踪文件，没加的文件会报
   "not tracked by Git" 或被静默忽略。改完文件、跑 nix 命令前先 `git add -A`。
2. **不要用 `sudo nix`**：会把 `~/.cache/nix` 弄成 root 属主，之后普通用户跑 nix
   报 `Permission denied ... fetcher-locks`。遇此问题：
   `sudo chown -R $USER ~/.cache/nix`（修一次即可），GUI 程序尤其不要 sudo（会丢显示授权）。
3. **不要提交 `result` 符号链接**（已在 .gitignore），构建产物用完删除。
4. **不要主动 push**：推送由仓库所有者手动进行（仓库为
   `github.com/LoTyenyee/LosFlake`）。文档示例里写这个实际地址即可；
   若所有者改名，同步更新各文档中的地址。需要提交时只做本地 commit，
   并在回复中报告 commit hash。
5. **flakes 需要 lock**：根 `flake.lock` 和每个子目录的 `flake.lock` 都提交；
   没有 lock 时解析分支（如 `nixos-unstable`）要访问 GitHub API，易被限流（403）。
   根目录 `nix flake update` 后，把新的根 lock 同步到各子目录：
   `cp flake.lock pkgs/<name>/flake.lock`（各子 flake 的 inputs 与根一致时）。
   lock 的 `narHash` 只能由 `nix flake lock` 根据真实下载生成/校验，**不要手工拼、
   不要从本机 store 里已有的源码目录抄**：渠道 tarball 与 GitHub tarball 的文件集不同、
   NAR 不同，本机有缓存时能蒙混过关，干净环境（CI）会报 `NAR hash mismatch`。

## 新增 / 升级一个软件

新增：

```bash
./scripts/new-pkg.sh <name>              # 生成 pkgs/<name>/{package.nix,flake.nix,AGENTS.md}
# 1. 编辑 pkgs/<name>/package.nix（规范见下，细节只写该包 AGENTS.md/头部注释）
# 2. 根 flake.nix 的 packagePaths 里加一行：<name> = ./pkgs/<name>/package.nix;
# 3. 完善 pkgs/<name>/AGENTS.md（模板骨架已生成，填该包的全部专属信息）
# 4. 根 README.md 收录表加一行（仅名称、一句话说明、链接到其 AGENTS.md）
# 5. 子 flake lock：cp flake.lock pkgs/<name>/flake.lock
git add -A
nix fmt
nix build .#<name> && nix flake check
```

升级已有包：改 `upstreamVersion`（存量包仍是 `version`）与 `hash`，并把
`pkgRevision` 重置为 1（hash 可查上游 Release 页的官方 sha256，或先填构建报错
给出的 `sha256-...`）；同步更新该包 AGENTS.md 中的版本说明；
根 README 如版本号有体现一并更新。版本号各层的写法见「版本号约定」。
通用规则（注册表、lock 同步、格式化、验证）与新增时相同，
该包的升级细节写进它的 `AGENTS.md`。

## 版本号约定

一个包涉及两层版本：**上游发布版本**（`upstreamVersion`）与**本地打包修订**（`pkgRevision`）。
按下面四种情形各写各的位置：

1. **日常打包 / 同一上游版本改动打包逻辑**：`version` 写上游版本（如 `0.4.2685`），
   本地修订记在 git——用 commit message `<pkg>: <上游版本> (<改了什么>)`，
   需要精确复现时用 `nix run github:LoTyenyee/LosFlake/<commit>#<name>` 或打 tag。
   `version` 保持与上游一致，src 的 URL/rev 由它派生，`meta` 也据此反映所包的上游版本。
2. **同一上游版本需要在 `version` 里体现重打包**（要让 `nix search` / `nix-env -u`
   看见本地修订时）：用双字段骨架

   ```nix
   upstreamVersion = "0.4.2685";
   pkgRevision = 1;      # 同一上游版本二次打包才 +1；升级上游版本时重置为 1
   version = upstreamVersion
     + lib.optionalString (pkgRevision > 1) "-r${toString pkgRevision}";
   ```

   后缀采用 `-rN`（`0.4.2685-r2`）：字母开头的后缀与上游可能发布的点号补丁
   （`0.4.2685.1`）互不冲突，排序上「高于本上游版本、低于下一个上游版本」，
   可用 `nix eval --impure --json --expr 'builtins.compareVersions "0.4.2685-r1" "0.4.2685"'` 自查。
   `src` 的 URL/rev 只吃 `upstreamVersion`。默认 `pkgRevision = 1` 时 `version` 等于上游版本。
3. **同一上游版本的两种构建变体要并存**（关更新版 / 带补丁版 / 不同依赖集）：
   把差异做成函数参数（如 `enableUpdateFeed ? false`），用 `pkg.override { … }` 取另一份；
   `version` 不变，`packagePaths` 仍只注册一个名字。
4. **两个上游版本要并存**：各占一个目录与注册名（`pkgs/alma/`、`pkgs/alma-0.4.2642/`），
   两边 `version` 分别写各自的上游版本；`pname` 与主包保持一致（unfree predicate、
   桌面入口、`meta.mainProgram` 都按 pname/name 判断）。

新包用 `pkgs/_template/package.nix` 的双字段骨架起步；各包 `AGENTS.md` 里记一行当前状态
（如 `上游 0.4.2685（本地修订 r1）`）。存量包直接写 `version = "<上游版本>"` 即等价于 `pkgRevision = 1`，
下次改动该包时再切到双字段写法。

## 打包规范

- `package.nix` 用 `callPackage` 风格：依赖写成函数参数由 nixpkgs 自动注入。
- 版本号与本地修订的写法见上节「版本号约定」。
- 获取 hash：先填预期值，`nix build` 报错里会给出正确的 `sha256-...`，复制回去即可；
  二进制包用 `fetchurl` + `hash`，无构建系统时可用 `writeShellScriptBin` / 解包路径。
- **必须有 `meta.mainProgram`**，根 flake 的 `apps` 靠它生成（`nix run` 入口）；
  例外：`writeShellScriptBin` 会自动写入同名 mainProgram（见 example-hello）。
- 平台受限的包必须写 `meta.platforms`（如 `[ "x86_64-linux" ]`）：
  根 flake 的 `checks` 会按它过滤，不在支持平台上构建；上游无对应平台产物时不要假装支持。
- 优先源码构建；确实成本过高（nightly 工具链、复杂前端构建链等）时允许重打包官方二进制
  （.deb/AppImage），但要在该包的 `package.nix` 头部注释和其 `AGENTS.md` 里写明：
  原因、上游链接、当前版本、升级方法（改哪两行）。
- 没有用上的依赖不要留在 buildInputs 里：二进制不链接、源码不调用的包不要声明。
  审计方法见下节；删依赖前确认重新构建后 `ldd` 仍无 `not found`。
- 每个包的怪癖和绕法写进该包的 `AGENTS.md`（实现层细节可再同步一份到
  `package.nix` 头部注释），不要只留在聊天记录里，也不要写进根文档。

## 重打包应用的依赖审计清单（逐项过）

以官方 .deb/AppImage 等重打包 GUI 应用时，`ldd` 全绿 ≠ 能用。必须额外检查：

1. **NEEDED 库**：`readelf -d` 列出全部，逐项在 buildInputs 里有对应包（autoPatchelfHook）。
2. **GIO 模块**：TLS 后端（如 `glib-networking` 的 `libgiognutls.so`）、代理模块、dconf 设置后端。
   缺 TLS 后端时 WebKit 的 https 资源（图片等）全挂，但后端自己用 rustls 的请求不受影响——
   症状具有欺骗性（文字正常、图片破图）。这类模块靠 `wrapGAppsHook3` 写进包装脚本的
   `GIO_EXTRA_MODULES`（前提是对应包在 buildInputs 里）。
3. **dlopen 的库**：`strings <二进制> | grep '\.so'`，关注 ICU、OpenSSL、zlib 等运行时
   dlopen 的库；非 FHS 的系统上找不到系统路径，需在包装器里给 `LD_LIBRARY_PATH`。
   注意：GUI 二进制可能 NEEDED 只有 libc（纯 Go/purego 等运行时 dlopen GTK/WebKit），
   `readelf` 全绿照样起不来 GUI——GUI 重打包必须跑这条 strings 审计（见 `pkgs/alma/`）。
4. **子进程继承**：被主程序拉起的外部工具（安装器、脚本、游戏本体等）继承包装环境。
   - 若子进程是 .NET 程序：评估 ICU 可用性；`DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1`
     可绕过 ICU 版本不兼容（nixpkgs 的 ICU 可能超出目标 .NET 版本支持范围，
     光给路径仍可能加载失败）。先确认它是否自带运行时（如包内 piton/dotnet），
     自带则不要再额外声明系统级 dotnet 依赖。
   - 外部命令工具（打开浏览器/文件夹、查系统设置等，如 `xdg-open`、`gdbus`、`gsettings`）：
     确认是靠系统 PATH 还是应在包装器 `PATH` 前缀里补对应包（`xdg-utils`、`glib` 的 bin 等）；
     顺手检查源码里所有 `Command::new(...)`，且确认缺失时上游是优雅降级还是硬失败。
5. **WebKit 媒体**：页面内视频/iframe 播放需要 GStreamer 插件路径
   （`gst-plugins-base/good`、`gst-libav` 等），`wrapGAppsHook3` 会写
   `GST_PLUGIN_SYSTEM_PATH`（前提是插件包在 buildInputs 里）。纯图片/文本界面可不加，
   但要意识到这是个缺口并在该包 AGENTS.md 里注明。
6. **桌面文件**：上游 `.desktop` 的 `Exec`/`Icon` 常写死 `/opt/<app>/...` 等 FHS 路径，
   原样装到 store 后从应用菜单启动会报路径不存在（终端直跑命令不受影响）——
   在 installPhase 把 `Exec` 改写为 `$out/bin/<mainProgram>`，图标路径同理检查。
7. **验证方法**：构建后看包装脚本实际注入了哪些变量；干净环境启动
   （`env -u LD_LIBRARY_PATH -u NIX_LD_LIBRARY_PATH`，保留显示会话变量）；
   GUI 问题可看 WebKit 缓存目录是否有新缓存、网络进程 `/proc/<pid>/maps`
   是否加载了对应模块；修复前后用同一方法对比再下结论。

## 验证命令

```bash
git add -A && nix fmt                      # 先 add 再跑 nix；formatter = nixfmt-tree 格式化整棵树
nix flake check                            # 根 check（当前系统 + meta.platforms 允许的包，已验证）
nix build .#<name> && ./result/bin/<mainProgram>   # 单包构建并实跑（GUI 包至少看能否启动到主界面）
rm -f result                               # 构建产物用完删除，不要提交（或用 nix build -o /tmp/<name> 避开）
nix flake check ./pkgs/<name>              # 子 flake 独立验证；必须带 ./ 前缀，裸路径会被当注册表名
ldd result/bin/.<wrapped-bin> | grep "not found"   # 应为空（重打包 GUI 包另过下方审计清单）
```

无单测/typecheck/lint 命令，不要编造；冒烟验证就是构建 + 运行。CI（`.github/workflows/ci.yml`）
在 push 到 main / PR 时跑同样的根 check，并逐个对子 flake 跑 `nix flake check "./pkgs/<name>"`（跳过 `_template`）。
本地改完以上命令至少过一遍。

## 提交约定

- 提交信息用简短祈使句，通用格式 `<pkg>: <动作>` 或 `docs:` / `init:` 等前缀，
  一次提交只做一件事（如 `add <pkg>`、`<pkg>: fix <问题>`、`<pkg>: bump to x.y.z`）。
- 提交前 `git status` 确认无 `result` 等产物；commit 后在回复里报告 hash，
  提醒所有者推送（见铁律 4）。
- 文档语言为中文；根 README 只写仓库整体信息，改动说明细节优先更新对应包的 AGENTS.md。
