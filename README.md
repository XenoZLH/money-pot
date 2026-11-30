# 存钱罐 · Money Pot

存钱罐是一个离线的个人资产账本，当前发布 Windows x64 桌面版。你可以记录「中国银行 → 活期」或「支付宝 → 余额、理财」等自定义项目的人民币余额。选定一个日期，就能查看当时各处有多少钱、合计多少，以及距离攒钱目标还有多远。

## 安装、启动与更新

1. 在 GitHub 仓库的 **Releases** 中打开所需版本，从 **Assets** 下载 `MoneyPot-1.2.0-windows-x64-Setup.exe`。本地构建的安装包位于 `dist/`。
2. 双击安装包，按中文向导安装，在 Windows 开始菜单搜索「存钱罐」启动。安装使用当前用户权限，运行时可离线使用。
3. 以后升级时，先保存编辑并关闭应用，再运行新版安装包。账本独立保存在 `%LOCALAPPDATA%\MoneyPot\ledger.json`，升级、卸载和重装均保留。换电脑前，可在「资产总览 → 数据管理」导出完整 JSON，到新电脑上预览并确认恢复。[安装与备份指南](docs/windows-release.md)

## 第一次记账

在「资产总览」选择日期，点击「新增记录」，添加来源和资产种类，填写余额。先在来源详情点击「保存」，再回到来源列表点击「保存」，整次修改就会写入本机。此后只需更新有变化的余额，其他项目会沿用上一次记录。

| 页面 | 可以查看的内容 |
| --- | --- |
| 资产总览 | 当日总资产、本月增加、可选时间范围的增长率与趋势，以及最近记录 |
| 统计分析 | 各来源的占比和走势。点击来源，可查看其组成及各类资产的历史 |
| 攒钱成就 | 当前目标、剩余金额、攒钱天数及历次达成记录 |
| 历史记录 | 每次保存的实际时间、账本日期与变更明细 |

若要在 Excel 中分析余额，可在「数据管理」导出 CSV。迁移或备份整个账本请使用 JSON，其中包含攒钱目标和更新历史。

## 从源码开发

已验证环境为 **Windows x64、Flutter 3.50.1（Dart 3.14.0）和 Visual Studio 2022 C++ 桌面工具**。将 Flutter SDK 的 `bin` 加入 PATH，在 VS Code 中安装 Flutter 扩展并打开项目根目录。在 PowerShell 准备应用与测试依赖：

```powershell
Push-Location src
flutter pub get
Pop-Location
Push-Location tests
flutter pub get
flutter test --no-pub
Pop-Location
```

- **调试演示数据**：在「运行和调试」选 **Money Pot · 演示账本** 后按 F5，可操作一份独立的九期虚构账本。选 **Money Pot · Windows** 则打开日常账本。
- **命令行启动**：在 `src/` 执行 `flutter run -d windows`。
- **生成安装包**：准备好 Inno Setup 后，在项目根目录运行 `.\src\windows\installer\build.ps1`，成品在 `dist/`。[完整开发与验收命令](docs/windows-development.md)

## 项目结构

| 路径 | 内容 |
| --- | --- |
| `src/lib/` | 页面、账本模型、统计、JSON 与 CSV 文件交换 |
| `src/windows/` | Windows 入口、原生文件对话框及 Inno Setup 安装器 |
| `tests/` | 单元与界面测试、Windows 验收脚本和虚构样例 |
| `experimental/` | 辅助工具和待验证的逻辑 |
| `docs/` | 项目规划、开发日志与发布指南 |

维护者可阅读 [Agent 工作指南](AGENTS.md)和[首次上传 GitHub 与发布新版指南](docs/github-release.md)。

## 许可证

存钱罐自身的代码与文档采用 MIT 许可证，允许使用、修改和分发；分发副本或实质性部分时须保留版权和许可声明。Flutter、Material UI 等第三方组件适用各自的许可。[MIT 许可证全文](LICENSE) · [第三方声明](docs/third-party/README.md)
