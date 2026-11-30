# Money Pot 工作指南

每位 Agent 在本工作区开始新对话时先阅读本文件，再阅读[最新交接](latest.md)和[项目规划](docs/plan.md)。[项目首页](README.md)面向应用用户及首次参与开发的人，历史验收见[阶段日志](docs/dev-log/)。

## 项目与数据约定

存钱罐使用 Flutter 和 Dart，当前发布目标为 Windows x64。用户按日期手动记录各来源与种类的余额。总览、统计、成就和历史均从本地账本得出。金额用整数分保存，余额按账本日期向前取最近一次记录。编辑器分两级保存，整本 JSON 恢复前先展示预览。改动这些操作时，应覆盖旧账本及历史日期的行为。

默认用户账本位于 `%LOCALAPPDATA%\MoneyPot`。开发和测试使用虚构数据，可通过 `MONEY_POT_DATA_DIR` 指向独立目录。仓库提供[九期演示账本](tests/fixtures/savings-demo.json)。

## 目录分工

| 位置 | 用途 |
| --- | --- |
| `docs/` | 总体方案、阶段日志、开发及发布指南 |
| `experimental/` | 辅助工具、原型和待验证逻辑；主程序独立于此目录运行 |
| `src/` | 每轮结束时可稳定运行的应用；Dart 入口在 `lib/main.dart` |
| `tests/` | 集中存放模型、文件、界面和 Windows 集成测试 |
| `dist/` | 本机生成的安装包、源码包和校验文件，作为 Release 附件分发 |
| `latest.md` | 记录最近一轮的变更、验证结果及下一步 |

## 开发与验收

1. 在项目根目录打开 VS Code。首次在 `src/` 和 `tests/` 分别执行 `flutter pub get`。选择「Money Pot · 演示账本」按 F5，可独立验证交互；「Money Pot · Windows」使用日常账本。
2. 修改主程序后，在两个包分别运行 `flutter analyze --no-pub`，并在 `tests/` 运行 `flutter test --no-pub`。从正常 Windows 入口检查受影响的操作。持久化或保存流程变更可用 `tests/windows/restart.ps1` 验证重启。
3. 每轮结束时在 `docs/dev-log/` 按日期记录事项、验证范围和遗留问题，对照规划标记已验收事项，并更新根目录 `latest.md`。清理构建缓存后，保留或恢复两个包的 Dart 索引。已有缓存时可分别执行 `flutter pub get --offline`。

## 安装器与公开发布

在根目录运行 `.\src\windows\installer\build.ps1` 生成当前用户安装包。使用时双击安装，之后从开始菜单启动；升级前保存并关闭应用，再运行新版安装包。安装器沿用 AppId 与用户级安装目录。安装验收使用独立测试账本，具体命令见[Windows 开发指南](docs/windows-development.md)。

项目自身采用[根目录 MIT 许可证](LICENSE)。源码归档及 Windows 安装包均须包含该文件，同时保留[第三方声明](docs/third-party/README.md)。变更分发文件后重新生成 SHA-256；发布前核对源码归档、安装结果及上传的附件。

Git 仓库、提交、推送、标签和 GitHub Release 由用户安排。只有获得对应操作的明确授权后才代为执行。首次发布步骤见[GitHub 发布指南](docs/github-release.md)。
