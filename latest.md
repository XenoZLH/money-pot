# 最新交接 · 2026-12-02

1.2.0+6 已增加 macOS 通用版。macOS 使用本地应用支持目录保存账本，原生文件对话框可打开 JSON 备份，或导出 JSON 和余额 CSV。

录入页已可修改来源名称、资产种类和产品名。改名沿用原资产编号与各日期的余额；更新日志记下旧名和新名。两包静态分析与 35 项测试通过。

已生成并挂载 `dist/MoneyPot-1.2.0-macos-universal.dmg`，核对 SHA-256、应用签名及两种架构。在 Apple Silicon 上验证启动、导出、恢复和重启，并通过 Rosetta 启动 Intel 切片读取恢复后的账本。

本机用 Flutter 和 Xcode 命令行工具组装了测试版。完整 Xcode 打包路径、GitHub Actions 和 Intel 实机仍待验证。当前 DMG 使用临时签名，尚未进行 Apple 公证。

[macOS 安装与构建](docs/macos-development.md) · [Windows 安装与更新](docs/windows-release.md) · [阶段日志](docs/dev-log/2026-12-02.md)
