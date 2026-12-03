# RESUME · 项目续接入口

最后更新：2026-12-04

当前阶段：阶段 2 · 本地插件已打包，双入口待复验

> 给 Agent：先读同目录的 `CLAUDE.md`。需要了解进度、决策或阶段验收时，再读 `docs/STATE.md`、`docs/DECISIONS.md`、`docs/plans/00-overview.md`。输出不超过 15 行的简报，涵盖目标、阶段与进度、关键决策、下一步和需确认点。发现文档与代码不符时先报告差异。简报后停住，等用户确认再动手。

## 一句话目标

用一套 Windows 本地 MCP 服务为 Claude Desktop 和 Claude Code CLI 提供前台桌面操作，支持按窗口读取和显式全屏操作。

## 当前状态

仓库现在位于工作区的 `repo/`，基线仍为 v0.4.0、提交 `662b6d8`。此前已完成 PowerShell 5.1 语法检查和 CLI 试加载。服务声明迁入 `.mcp.json` 后，原生 Windows 校验和 CLI 试加载待复跑。桌面版试装包 `computer-use.plugin` 位于上一级工作区根目录，可通过 **Customize → Plugins → Add → Upload plugin** 上传，在本机 Cowork 会话确认 MCP 连通并做记事本验收。审阅工作树 diff 后再决定何时提交和推送。

## 必须保留的决策

CLI 与桌面版共用 `desktop.ps1`。窗口模式为默认，全屏需显式选择。Windows 后台输入暂不纳入范围。详见 [决策记录](docs/DECISIONS.md)。

## 本阶段相关文件

开发约定见 [CLAUDE.md](CLAUDE.md)。进度和已知问题见 [STATE.md](docs/STATE.md)。阶段验收见 [阶段计划](docs/plans/00-overview.md)。

## 可选文件

无。

## 已知问题与风险

桌面版插件能否上传并启动本地服务，还需在当前部署实测。GitHub 市场只会拉取已推送的内容。若插件上传不可用且部署允许手动添加本地 MCP，可完全退出应用后，用 `install.cmd` 更新由 **Edit config** 确认的配置文件。见 [安装说明](README.md#claude-desktop-接入windows)。
