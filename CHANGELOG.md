# Changelog

本项目遵循 [Semantic Versioning](https://semver.org/lang/zh-CN/)。

## [1.1.0] - 2026-12-11

### Added

- `-MaxText`：限制单条用户/助手正文长度，默认不截断
- `-MaxReasoning`：限制单条思考过程长度，默认不截断
- `-Redact`：可选脱敏，替换常见 GitHub token、API key、AWS key、Bearer token、密码和私钥
- 未识别 part 类型会输出占位提示并统计，不再静默丢弃
- 未关联到消息的孤儿 part 会追加到文件末尾的「孤立内容」章节
- 导出结束后打印每个会话的文件大小，超大文件会给出精简提示

### Changed

- 使用 SQLite `backup` API 创建一致性快照，并执行 `integrity_check`，避免 `db`/`-wal`/`-shm` 分别复制导致的撕裂
- 快照失败时自动重试，仍失败则回退文件复制并明确警告
- Python 检测优先使用 `py -3`，跳过 Microsoft Store 的 `WindowsApps` 存根，并要求 Python 3.8+
- Markdown 改为流式写入，不再把所有内容堆在内存中一次性 join
- 临时目录删除失败时会打印残留路径和安全警告；`-KeepTemp` 会提示目录内含完整数据库
- 更新 README 参数表、工作原理和常见问题

### Fixed

- 修复未知 part 类型和孤儿 part 导致内容悄悄丢失的问题
- 降低大会话导出时的内存占用和卡死风险

## [1.0.1] - 2026-12-11

### Changed

- README 只保留面向用户的文档，维护者说明移到 `CONTRIBUTING.md`
- 修复 README 中重复的代码块围栏

## [1.0.0] - 2026-12-11

### Added

- 自动扫描 DevEco Code（DevEco Studio 插件版）数据库
- 按工作区、会话 ID 或全部会话导出 Markdown
- 保留思考过程、工具调用、文件引用和上下文压缩点
- 工具输出长度限制（`-MaxToolOutput`）
- 默认复制数据库副本后只读分析，不修改原库
- 双击菜单启动器 `Export-DevEcoChat.cmd`，界面为简体中文并自动切换 UTF-8 代码页
- 支持把工作区文件夹拖到 `.cmd` 上直接导出
- 本地打包脚本和 GitHub Actions 自动发布工作流

### Fixed

- 修复菜单在标准输入结束（EOF）时无限循环刷屏的问题
- 修复双击 `.ps1` 时窗口一闪而过的问题（改用 `.cmd` 启动）
- 菜单输入自动忽略首尾空格
