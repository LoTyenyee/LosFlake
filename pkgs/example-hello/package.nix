# 示例包：仅用于验证总仓结构可以正常构建/运行，收录真实软件后可删除。
# 真实软件通常改为 stdenv.mkDerivation + fetchFromGitHub/fetchurl（见 _template）。
{
  lib,
  writeShellScriptBin,
}:

writeShellScriptBin "example-hello" ''
  echo "Hello from LosFlake! 这是一个示例包，构建成功即说明总仓结构可用。"
''
# writeShellScriptBin 会自动写入 meta.mainProgram = "example-hello"
