# Changelog

本项目遵循 [Semantic Versioning](https://semver.org/lang/zh-CN/)。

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
