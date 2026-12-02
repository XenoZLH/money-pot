# macOS 开发、构建与安装

## 构建通用 DMG

使用 Flutter 3.50.1 和完整的 Xcode。安装后启动 Xcode 并完成首次设置，在终端运行 `xcodebuild -version` 确认工具可用。[Flutter 的 macOS 环境配置](https://docs.flutter.dev/platform-integration/macos/setup)

在仓库根目录运行：

```sh
bash src/macos/installer/build.sh
```

脚本构建 Release 应用，检查 Apple Silicon（arm64）和 Intel（x86_64）版本的应用、Flutter 引擎及 Dart AOT 框架，并验证应用签名。成品为 `dist/MoneyPot-<版本>-macos-universal.dmg`，同目录提供 SHA-256 校验文件。在 `dist/` 中运行 `shasum -a 256 -c MoneyPot-*-macos-universal.dmg.sha256` 可核对文件。

GitHub 上可进入 **Actions → Build macOS DMG → Run workflow**。运行结束后，在 **Artifacts** 中下载 `MoneyPot-macos-universal` 并解压，取得 DMG 和校验文件。

## 安装与备份

1. 打开 DMG，将 MoneyPot 拖入「应用程序」，再从「应用程序」打开。升级前保存并退出，再拖入新版并选择替换。
2. 日常账本位于 `~/Library/Application Support/MoneyPot/ledger.json`。更新应用时，账本仍在该目录。
3. 去「资产总览 → 数据管理」导出 JSON 备份或余额 CSV。Windows 与 macOS 版使用同一种 JSON 备份格式。迁移时选择备份、查看预览，再确认恢复。

脚本默认产出本地或内部测试包，使用临时签名。面向普通用户公开分发前，应使用项目维护者的 Developer ID 签名，并提交 Apple 公证，让下载的应用通过 Gatekeeper 检查。[Apple 公证文档](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)

## 开发与验收

在仓库根目录执行以下命令，可在一份独立的演示账本上调试：

```sh
demo="$(mktemp -d)"
cp tests/fixtures/savings-demo.json "$demo/ledger.json"
(cd src && MONEY_POT_DATA_DIR="$demo" flutter run -d macos)
```

改动后分别运行：

```sh
(cd src && flutter pub get && flutter analyze --no-pub)
(cd tests && flutter pub get && flutter analyze --no-pub && flutter test --no-pub)
```

安装后验证首次启动、保存后退出重开、JSON/CSV 导出、取消文件选择、预览和确认恢复。使用独立账本验证安装包时，可在终端用 `MONEY_POT_DATA_DIR="$demo" /Applications/MoneyPot.app/Contents/MacOS/MoneyPot` 启动应用。
