# example-hello（示例包）

仅用于验证总仓库结构（根 flake 聚合、子 flake 独立安装、CI）可以正常工作，
**不是真实软件**。用 `writeShellScriptBin` 打包一个打印问候语的脚本。
收录足够真实软件后可以删除（记得同步移除根 `flake.nix` 的 `packagePaths`
登记与根 README 收录表中的行）。
