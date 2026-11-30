# 首次上传 GitHub 并发布 Windows 版

首次发布分两步。仓库存放可浏览和构建的源码，**Releases** 存放用户可以双击运行的 Windows 安装包。以下命令从项目根目录的 PowerShell 执行。

## 1. 创建空仓库

登录 GitHub，点击右上角 **+ → New repository**。例如取名 `money-pot`，需要公开时选择 **Public**。本地已有 README、.gitignore 和 MIT LICENSE，创建时将这三项初始化选项留空。创建完成后，在 **Quick setup** 中复制 **HTTPS** 仓库地址。[GitHub 官方操作说明](https://docs.github.com/en/migrations/importing-source-code/using-the-command-line-to-import-source-code/adding-locally-hosted-code-to-github)

## 2. 提交本地源码

下面是尚未初始化 Git 的工作区的首次操作。在 VS Code 中打开包含 `README.md` 的项目根目录，选择「终端 → 新建终端」，执行：

```powershell
git init -b main
git add -- .gitignore .vscode README.md AGENTS.md LICENSE latest.md docs experimental src tests
git status --short
git diff --cached --stat
```

检查待提交列表中包含根目录 `LICENSE`、两个包的 `pubspec.lock` 和虚构演示账本。个人备份或导出的 CSV 请留在仓库之外。项目的 `.gitignore` 已排除 `dist/`、构建缓存和本机 SDK 设置。确认列表后执行：

```powershell
git commit -m "Release Money Pot 1.1.1"
```

如果 Git 提示缺少作者身份，使用 `git config user.name "你的公开署名"` 和 `git config user.email "你的提交邮箱"` 设置当前仓库，再重试提交。希望隐藏个人邮箱时，可从 GitHub 的 **Settings → Emails** 复制账号提供的 noreply 地址。

## 3. 推送到仓库

```powershell
$repoUrl = Read-Host '粘贴刚刚复制的 GitHub HTTPS 仓库地址'
git remote add origin $repoUrl
git remote -v
git push -u origin main
```

核对 `origin` 指向自己的仓库；首次推送按提示在浏览器登录 GitHub。刷新仓库页面，应能看到 README、LICENSE 和源码目录。如果之前已经配置过 `origin`，先运行 `git remote -v` 检查已有地址。

## 4. 发布可下载的安装包

1. 在仓库主页打开 **Releases → Draft a new release**（首次发布时也可能显示 **Create a new release**）。
2. 新建标签 `v1.1.1`，目标选择刚推送的 `main` 提交，标题填写「存钱罐 1.1.1」。
3. 从本机 `dist/` 拖入以下三个文件。GitHub 自动生成的 **Source code** 归档也会出现在 Release 中；校验清单对应手动上传的这两份项目产物。
   - `MoneyPot-1.1.1-windows-x64-Setup.exe`，供 Windows 用户双击安装。
   - `MoneyPot-1.1.1-source.zip`，经过整理的源码、测试与文档。
   - `SHA256SUMS.txt`，上述两份文件的 SHA-256。
4. 在发布说明中写明平台为 Windows x64，支持当前用户离线安装与覆盖升级。核对标签和附件后点击 **Publish release**。若想稍后公开，可先选择 **Save draft**。[GitHub 官方 Release 指南](https://docs.github.com/en/repositories/releasing-projects-on-github/managing-releases-in-a-repository)

以后发布新版本时，提交并推送新源码，为对应提交创建新版本标签，上传同一版本的安装包、源码包和校验文件即可。
