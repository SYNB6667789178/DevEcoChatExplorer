# 参与开发

这份文档面向维护者和贡献者；普通用户请看 [README.md](README.md)。

## 目录结构

```text
.
├─ Export-DevEcoChat.ps1        # 导出器（真正干活的脚本）
├─ Export-DevEcoChat.cmd        # 双击启动器
├─ scripts/
│  └─ build-release.ps1         # 本地打包脚本
├─ .github/workflows/release.yml
├─ VERSION
├─ CHANGELOG.md
├─ SECURITY.md
├─ README.md
├─ CONTRIBUTING.md
└─ LICENSE
```

## 本地测试

```powershell
# 列出本机 DevEco Code 的工作区和会话
.\Export-DevEcoChat.ps1 -List

# 导出一个小会话到默认 exports 目录
.\Export-DevEcoChat.ps1 -Workspace "D:\MyApplication11" -SessionId "ses_xxx"
```

测试 `.cmd` 菜单时，建议用重定向输入模拟按键，避免窗口一直等待：

```powershell
cmd /c "echo 0 | .\Export-DevEcoChat.cmd"
cmd /c "echo 9 | .\Export-DevEcoChat.cmd"
```

## 打包

```powershell
.\scripts\build-release.ps1 -Version 1.1.0
```

输出：

```text
dist\DevEcoChatExplorer-v1.1.0.zip
dist\DevEcoChatExplorer-v1.1.0.zip.sha256
```

## 发布

首次上传：

```powershell
git remote add origin https://github.com/SYNB6667789178/DevEcoChatExplorer.git
git push -u origin main
git push origin v1.0.0
```

之后发布新版本：

```powershell
git tag v1.0.1
git push origin v1.0.1
```

推送 `v*` 标签后，GitHub Actions 会运行 `.github/workflows/release.yml`，自动构建 zip 并创建 Release。

## 提交前检查

- 确认 `exports/`、`*.db`、导出的 `*.md` 没有被加入暂存区
- 确认 `.cmd` 使用 UTF-8 无 BOM、CRLF 换行
- 确认 `.ps1` 使用 UTF-8 BOM、CRLF 换行
- 运行一次 `-List` 和一个最小会话导出
- 用一个临时 SQLite 库验证这些分支：未知 part 类型、孤儿 part、`-Redact`、`-MaxText`、`-MaxReasoning`

临时库至少需要 `session`、`message`、`part` 三张表；可以复制真实库后删改数据，或在 `%TEMP%` 下用 Python 脚本构造。验证时使用 `-DbPath <临时库> -NoCopy -All`，避免误读实时数据库。
