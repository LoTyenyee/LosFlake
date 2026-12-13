# LosFlake

个人维护的 flake 软件合辑：把不在 nixpkgs / 需要固定版本或预编译二进制的软件
打包成 Nix flake，集中放在这一个 GitHub 仓库里，方便到处安装。

每个软件都收录在本仓库的一个子目录中，既可以通过根 flake 统一安装，
也可以通过子目录自带的 flake 独立安装。各软件的具体说明、已知问题与
使用注意事项见其子目录下的 `AGENTS.md`。

> 仓库： <https://github.com/LoTyenyee/LosFlake>

## 收录的软件

| 名称 | 说明 | 详情 |
| --- | --- | --- |
| `celemod` | CeleMod — Celeste 的替代 Mod 管理器（仅 x86_64-linux） | [pkgs/celemod/AGENTS.md](pkgs/celemod/AGENTS.md) |
| `alma` | Alma — AI 助手桌面应用（官方 .deb 重打包，仅 x86_64-linux） | [pkgs/alma/AGENTS.md](pkgs/alma/AGENTS.md) |
| `example-hello` | 示例包：验证总仓结构，收录真实软件后可删除 | [pkgs/example-hello/AGENTS.md](pkgs/example-hello/AGENTS.md) |

## 安装 / 使用

前提：已启用 flakes（`experimental-features = nix-command flakes`）。

```bash
# 直接运行（不安装）
nix run github:LoTyenyee/LosFlake#<name>

# 安装到 profile
nix profile install github:LoTyenyee/LosFlake#<name>

# 指定版本（branch / tag / commit）
nix run github:LoTyenyee/LosFlake/v1.0.0#<name>
nix profile install github:LoTyenyee/LosFlake/<commit>#<name>

# 从子目录独立安装
nix run "github:LoTyenyee/LosFlake?dir=pkgs/<name>"#<name>
```

### 作为 input 用在自己的 flake / NixOS 配置里

```nix
inputs.LosFlake.url = "github:LoTyenyee/LosFlake";

# 方式一：直接引用 packages
#   inputs.LosFlake.packages.${system}.<name>

# 方式二：使用 overlay
nixpkgs.overlays = [ inputs.LosFlake.overlays.default ];
# 然后 pkgs.<name> 即可用
```

## 本地开发

```bash
git add -A                 # git flake 只看已跟踪文件，新建文件必须先 add
nix flake check            # 检查（构建当前平台支持的全部 packages）
nix build .#<name>         # 构建单个包，结果在 ./result
nix run .#<name>           # 运行单个包
nix fmt                    # 格式化
nix flake update           # 更新根 flake.lock（nixpkgs 版本）
```

## 目录结构

```
.
├── flake.nix                  # 总入口：聚合下面所有包
├── flake.lock                 # 锁定 nixpkgs 版本（请提交到 git）
├── README.md                  # 本文件：仓库整体介绍
├── AGENTS.md                  # 给 AI 代理看的仓库流程与规则
├── pkgs/
│   ├── _template/             # 新包模板，不参与构建
│   └── <name>/                # 每个软件一个目录
│       ├── package.nix        #   打包文件（真正的打包逻辑）
│       ├── flake.nix          #   独立 flake，使该目录可单独安装
│       ├── flake.lock         #   子 flake 的 lock（请提交）
│       └── AGENTS.md          #   该软件的说明与已知问题（给 AI 代理看）
├── scripts/new-pkg.sh         # 从模板新建一个包
└── .github/workflows/ci.yml   # 推送时自动 nix flake check
```

## 新增一个软件

```bash
./scripts/new-pkg.sh <name>   # 生成 pkgs/<name>/ 骨架
# 编辑 pkgs/<name>/package.nix（打包细节见 AGENTS.md）
# 在根 flake.nix 的 packagePaths 里登记该包
# 同步更新上面的收录表，并为该包写 pkgs/<name>/AGENTS.md
nix build .#<name> && nix flake check
```

## License

MIT（单个软件以其 `package.nix` 中的 `meta.license` 为准）。
