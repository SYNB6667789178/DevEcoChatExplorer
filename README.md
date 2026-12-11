# DevEco Chat Exporter

把 **DevEco Code（DevEco Studio 插件版）** 的聊天记录导出为 Markdown。

> English: A Windows PowerShell + Python tool that exports DevEco Code chat history to Markdown, including tool calls, reasoning and context-compaction markers. It reads a temporary copy of the SQLite database and never modifies the original.

![Platform](https://img.shields.io/badge/platform-Windows-blue)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE)
![Python](https://img.shields.io/badge/Python-3.8%2B-3776AB)
![License](https://img.shields.io/badge/license-MIT-green)

---

## 功能

- 自动扫描本机的 DevEco Code 数据库，无需手动找路径
- 按**工作区**、**会话 ID** 或**全部会话**导出
- 保留用户消息、助手回复、思考过程、工具调用、文件引用和上下文压缩点
- 工具输出过长时可自动截断，避免生成超大文件
- 默认先复制 `db + wal + shm` 到临时目录再读取，**不修改原数据库**
- 支持双击菜单、拖拽工作区文件夹、命令行三种用法
- 输出 UTF-8 Markdown，文件名自动清理非法字符

## 环境要求

| 项目 | 要求 |
|---|---|
| 系统 | Windows 10 / 11 |
| PowerShell | 5.1 或更高（系统自带即可） |
| Python | 3.8+，`python` 或 `py -3` 能在 PATH 中找到 |
| DevEco | 安装 DevEco Studio 插件版，并至少使用过一次聊天 |

## 快速开始

### 方式一：下载发行版（推荐）

1. 打开仓库的 **Releases** 页面，下载 `DevEcoChatExporter-v*.zip`。
2. 解压到任意目录（路径尽量不要包含特殊字符）。
3. 双击 `Export-DevEcoChat.cmd`。
4. 选择 `1` 列出工作区和会话，或选择 `2` 输入工作区路径导出。
5. 导出结果默认保存在脚本旁边的 `exports\` 文件夹。

> 不要直接双击 `Export-DevEcoChat.ps1`。Windows 对 `.ps1` 双击的默认处理会导致窗口一闪而过，`.cmd` 是专门的双击入口。

### 方式二：从源码运行

```powershell
git clone https://github.com/<your-name>/deveco-chat-exporter.git
cd deveco-chat-exporter
```

> 把 `<your-name>` 替换成你的 GitHub 用户名；如果你改了仓库名，也要同步替换 `deveco-chat-exporter`。

```powershell

# 列出所有工作区和会话
powershell -NoProfile -ExecutionPolicy Bypass -File .\Export-DevEcoChat.ps1 -List

# 导出指定工作区
powershell -NoProfile -ExecutionPolicy Bypass -File .\Export-DevEcoChat.ps1 -Workspace "D:\MyApplication11"
```

## 使用

### 双击菜单

双击 `Export-DevEcoChat.cmd`，按提示操作：

```text
1. 列出工作区和会话
2. 导出指定工作区
3. 导出全部工作区
0. 退出
```

### 拖拽导出

把工作区文件夹直接拖到 `Export-DevEcoChat.cmd` 上，会立即导出该工作区。

### 命令行参数

| 参数 | 说明 |
|---|---|
| `-Workspace <path>` | 导出指定工作区，例如 `D:\MyApplication11` |
| `-SessionId <id>` | 只导出指定会话，例如 `ses_e01c329a...` |
| `-All` | 导出数据库里的全部会话 |
| `-List` | 只列出工作区和会话，不导出（不要和其他筛选参数混用） |
| `-OutDir <path>` | 输出目录，默认是脚本目录下的 `exports` |
| `-DbPath <path>` | 手动指定 `deveco-stable.db`，跳过自动扫描 |
| `-NoTools` | 不导出工具调用详情 |
| `-NoReasoning` | 不导出思考过程 |
| `-MaxToolOutput <n>` | 单个工具输出最多保留的字符数，默认 `4000`；`0` 表示不截断 |
| `-NoCopy` | 直接读取指定数据库，不复制；仅当 `-DbPath` 已经是安全副本时使用 |
| `-KeepTemp` | 保留临时目录，便于排查问题 |

### 常用示例

```powershell
# 先看看有哪些工作区和会话
.\Export-DevEcoChat.ps1 -List

# 导出某个工作区的全部会话
.\Export-DevEcoChat.ps1 -Workspace "D:\MyApplication11"

# 只导出其中一个会话
.\Export-DevEcoChat.ps1 -Workspace "D:\MyApplication11" -SessionId "ses_e01c329a6ffepopMt9Qrsq7Crh"

# 导出全部会话到自定义目录
.\Export-DevEcoChat.ps1 -All -OutDir "D:\Backup\DevEcoChat"

# 生成精简版：不含工具输出和思考过程
.\Export-DevEcoChat.ps1 -Workspace "D:\MyApplication11" -NoTools -NoReasoning

# 工具输出最多保留 1000 字符
.\Export-DevEcoChat.ps1 -Workspace "D:\MyApplication11" -MaxToolOutput 1000
```

## 输出说明

默认输出目录：

```text
<脚本目录>\exports\
```

文件名格式：

```text
YYYY-MM-DD_会话标题_ses_xxxxxxxxxxxx.md
```

Markdown 内容包含：

- 工作区、会话标题、会话 ID、时间范围、消息数
- 每条消息的角色和时间
- 思考过程（可折叠）
- 工具调用及输入/输出（可折叠）
- 文件引用
- 上下文压缩点标记
- 错误信息

## 工作原理

1. 扫描 `%LOCALAPPDATA%\Huawei\DevEcoStudio*\deveco-code\v1\data`（以及 `%APPDATA%` 下的对应目录）中的 `*.db`。
2. 选择最近修改的 `deveco-stable.db`，或使用 `-DbPath` 指定的数据库。
3. 把 `db`、`db-wal`、`db-shm` 复制到 `%TEMP%\deveco-export-*`。
4. 用 Python 标准库 `sqlite3` 只读查询 `session`、`message`、`part` 表。
5. 按工作区/会话筛选，渲染为 Markdown。
6. 删除临时目录（使用 `-KeepTemp` 时保留）。

整个过程不访问网络，不上传任何数据，不修改 DevEco 的原数据库。

## 隐私与安全

导出的 Markdown 可能包含：

- 你的聊天内容
- 项目路径和文件名
- 源代码片段
- 命令输出
- 可能出现的令牌、密钥或个人信息

**不要把 `exports\`、`*.db` 或导出的 `.md` 提交到公开仓库。** 本项目的 `.gitignore` 已经排除了默认导出目录和常见数据库文件，但仍建议上传前用 `git status` 检查一遍。

## 常见问题

### 双击后窗口一闪而过

双击 `Export-DevEcoChat.cmd`，不要双击 `.ps1`。

### 找不到数据库

确认 DevEco Studio 插件版已经运行过并产生过聊天记录，然后执行：

```powershell
.\Export-DevEcoChat.ps1 -List
```

如果仍然找不到，可以手动指定：

```powershell
.\Export-DevEcoChat.ps1 -DbPath "C:\Users\<你>\AppData\Local\Huawei\DevEcoStudio6.0\deveco-code\v1\data\deveco-stable.db" -Workspace "D:\MyApplication11"
```

### 提示需要 Python 3

安装 Python 3，并确保下面任一命令可用：

```powershell
python --version
py -3 --version
```

### 中文乱码

脚本会主动把控制台和 Python 输出设置为 UTF-8。如果仍然乱码，建议使用 Windows Terminal，或在运行前执行：

```bat
chcp 65001
```

### 导出的 Markdown 太大，打开很卡

精简导出：

```powershell
.\Export-DevEcoChat.ps1 -Workspace "D:\MyApplication11" -NoTools -NoReasoning -MaxToolOutput 1000
```

### 数据库被 DevEco 占用

默认会复制副本再读取，一般不受影响。如果复制失败，请关闭 DevEco Studio 后重试，或先把数据库复制到其他目录再用 `-DbPath` 读取。

### `-List` 没有任何输出

确认数据库不是空库，并检查是否使用了 `-Workspace`、`-SessionId` 或 `-All`；`-List` 只在没有其他筛选参数时列出全部会话。

## 开发与发布

生成发行包：

```powershell
.\scripts\build-release.ps1 -Version 1.0.0
```

输出：

```text
dist\DevEcoChatExporter-v1.0.0.zip
dist\DevEcoChatExporter-v1.0.0.zip.sha256
```

首次上传到 GitHub：

```powershell
git remote add origin https://github.com/<your-name>/deveco-chat-exporter.git
git push -u origin main
git push origin v1.0.0
```

之后发布新版本：

```powershell
git tag v1.0.0
git push origin v1.0.0
```

推送标签后，GitHub Actions 会自动构建 zip 并创建 Release。工作流文件见 `.github/workflows/release.yml`。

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
└─ LICENSE
```

## License

[MIT](LICENSE)
