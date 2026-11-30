# Windows 开发与构建

## 工具与首次运行

本版使用 Flutter 3.50.1、Dart 3.14.0、Visual Studio 2022 Build Tools 的「使用 C++ 的桌面开发」工作负载及 Windows SDK。依赖版本记录在两个 `pubspec.lock` 中。使用 VS Code 时安装 Flutter 扩展（Dart-Code.flutter）及其依赖 Dart 扩展。构建安装器另需 Inno Setup，本次使用 7.1.1 和简体中文语言文件。

将 Flutter SDK 的 `bin` 加入用户 PATH，重启 VS Code。打开包含 `src` 和 `tests` 的项目根目录。在 PowerShell 执行：

```powershell
flutter doctor -v
flutter devices
Push-Location src
flutter pub get
Pop-Location
Push-Location tests
flutter pub get
Pop-Location
```

首次准备环境需要获取依赖，之后 F5 的准备任务可以离线运行。VS Code 如提示选择 SDK，请选 Flutter SDK 根目录。开发机可自行设置 `dart.flutterSdkPath`。清理构建缓存后，在两个目录分别执行 `flutter pub get --offline` 可恢复包索引。

## 调试与演示

在「运行和调试」选择 **Money Pot · Windows** 后按 F5，或在 `src` 运行 `flutter run -d windows`。入口是 `lib/main.dart`。

选择 **Money Pot · 演示账本** 后按 F5，首次启动会将[九期虚构账本](../tests/fixtures/savings-demo.json)复制到 `%TEMP%\MoneyPot-feature-demo`。后续调试会读回这份副本。选择 2026-11-26 可核对总资产 ¥44,500、本月增加 ¥2,000 和目标差额 ¥5,500。也可以为应用进程设置 `MONEY_POT_DATA_DIR` 指定独立测试目录。[真实账本位置与备份](windows-release.md)

## 测试

从根目录运行：

```powershell
Push-Location src
flutter analyze --no-pub
Pop-Location
Push-Location tests
flutter analyze --no-pub
flutter test --no-pub
Pop-Location
.\tests\windows\restart.ps1
```

重启测试使用独立临时目录，驱动 Windows 界面写入、关闭和重开，核对总额、成就和历史。最后重建普通调试入口。测试目录路径会输出到终端。

## 构建 Windows x64 离线安装包

从项目根目录执行以下命令。脚本使用 PATH 中的 Flutter，调用 Visual Studio 的 vswhere 寻找 x64 CRT，再通过 ISCC 生成安装包。可用 `-Flutter`、`-RuntimeDir` 和 `-Compiler` 指定工具路径。

```powershell
.\src\windows\installer\build.ps1
Get-FileHash .\dist\MoneyPot-1.2.0-windows-x64-Setup.exe -Algorithm SHA256
```

更新版本时修改 `src/pubspec.yaml` 的版本号及构建号。Inno Setup 从编译好的 exe 读取版本号。同一产品沿用安装器的 AppId 与当前用户目录。安装包包含 Flutter 引擎、资源、依赖声明和 VC++ 运行库。本次编译器标注为非商业使用版本。

在**没有安装存钱罐**的普通用户 Windows 桌面会话中，用 64 位 PowerShell 执行以下验收。脚本以虚构账本检查窗口金额、主账本和上版备份的哈希，并核对快捷方式与卸载信息。可选的 `-BaselineSetup` 用于验证从旧版升级，`-ZipExe` 接受已解压的旧版可执行文件。

```powershell
.\tests\windows\installer.ps1 -UpdateSetup .\dist\MoneyPot-1.2.0-windows-x64-Setup.exe
```

## 维护入口

- `ledger.dart`、`record_draft.dart`、`savings.dart` 定义账本模型、按日期提交和成就结算。
- `ledger_store.dart`、`ledger_exchange.dart` 处理文件锁、备份、恢复和 CSV。Windows 文件选择通过 `windows/runner/ledger_dialog.cpp`。
- `overview.dart` 组织页面导航。`dashboard.dart`、`statistics.dart` 和 `trend_chart.dart` 展示账本统计。
- [总体方案](plan.md)说明金额和日期的计算口径。[阶段日志](dev-log/2026-11-30.md)记录历史验收。
