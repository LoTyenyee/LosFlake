#!/usr/bin/env bash
# 用法: ./scripts/new-pkg.sh <name>
# 从 pkgs/_template 复制出 pkgs/<name>/，替换占位符，并打印下一步操作。
set -euo pipefail

name="${1:?用法: $0 <name>}"
root="$(cd "$(dirname "$0")/.." && pwd)"
dest="$root/pkgs/$name"

[ "$name" != "_template" ] || { echo "不能用保留名 _template"; exit 1; }
[ -e "$dest" ] && { echo "已存在: $dest"; exit 1; }

mkdir -p "$dest"
for f in package.nix flake.nix AGENTS.md; do
  sed "s/REPLACE_NAME/$name/g" "$root/pkgs/_template/$f" > "$dest/$f"
done

cat <<EOF
已创建 $dest/{package.nix,flake.nix,AGENTS.md}
接下来手动完成:
  1. 编辑 pkgs/$name/package.nix：填 upstreamVersion（+ pkgRevision 按需递增）/ src / hash
     / 构建依赖 / installPhase / meta（版本号写法见根 AGENTS.md「版本号约定」）
  2. 在根 flake.nix 的 packagePaths 里加一行:
       $name = ./pkgs/$name/package.nix;
  3. 完善 pkgs/$name/AGENTS.md（该包的说明与已知问题），并在根 README 收录表加一行链接
  4. 同步子 flake lock: cp flake.lock pkgs/$name/flake.lock
  5. 验证: nix build .#$name && ./result/bin/$name
           nix flake check
EOF
