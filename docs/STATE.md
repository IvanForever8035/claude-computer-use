# 项目状态

最后更新：2026-12-04

当前阶段：阶段 2 · 本地插件已打包，双入口待复验

## 一句话目标

维护一套可同时接入 Claude Desktop 和 Claude Code CLI 的 Windows 桌面操作工具。

## 当前状态

v0.4.0 基线为 `main` 上的 `662b6d8`。插件通过 stdio 暴露 `desktop_window`、`desktop_read`、`desktop_act` 和 `desktop_finish`。读取支持窗口 UIA、OCR、图像以及显式全屏捕获。输入支持点击、移动、拖拽、滚轮、文本、粘贴和已映射的组合键。CLI 有收尾钩子；桌面版优先通过插件市场安装，`install.cmd` 保留为本地 MCP 配置的备选。

此前已在桌面版记事本中手测右键菜单、双击和拖拽选字、`Ctrl+A`、`Ctrl+Z`、多行粘贴及屏幕坐标点击输入。滚轮调用返回成功，实际滚动距离尚未验证。整理本目录时已比对源码、校验 Git 历史和文档引用。迁移到新路径后的 Windows 装载和 CLI 回归安排在阶段 2。

## 迁移验证

仓库整体移入工作区子目录 `repo/`，保留 `.git`、源码和未提交改动。移动后 `main` 的 HEAD 与本地 `origin/main` 仍同为 `662b6d8`，插件清单版本为 `0.4.0`。首次迁移核对时，工作树仅有五份新增框架文档，`git fsck --full --no-reflogs` 通过。仓库为非浅克隆，HEAD 可追溯至根提交 `82c5569`，共 9 个提交。此前 `desktop_window` 和全屏 OCR 收到过工具响应。当前会话的桌面 MCP 已断开，实际应用配置路径尚未确认。

## 原生 Windows 校验

Windows PowerShell 5.1.22621.4111 解析 `desktop.ps1` 无错误。Claude Code 2.1.335 执行 `claude plugin validate .` 退出码为 0，报告缺少目录图标 `ICON-MISSING`。用 `claude --plugin-dir .` 试加载后，`/mcp` 显示 `plugin:computer-use:desktop` 提供 4 个工具。本次试加载覆盖工具注册与枚举，记事本输入与 CLI 收尾回焦仍待复测。服务声明迁到 `.mcp.json` 后已重新执行 `claude plugin validate .` 并通过，报告作者信息、根目录 `CLAUDE.md` 和目录图标三项警告；`claude --plugin-dir .` 试加载尚未复跑。

## 插件分发

服务声明从 `.claude-plugin/plugin.json` 移到插件根目录 `.mcp.json`，`-File` 使用 `${CLAUDE_PLUGIN_ROOT}/desktop.ps1`，由宿主替换为插件安装目录。试装包 `computer-use.plugin` 位于工作区根目录。已校验压缩包及关键运行文件与 `repo/` 中的副本一致。本机已通过插件页安装，本轮 Code 会话确认服务启动并提供 4 个工具，记事本输入、右键、双击、拖拽选字、快捷键、滚动、屏幕捕获和坐标输入均已初步实测；多行粘贴、Cowork 会话和 CLI 回焦未验证。部署策略和其他机器未验证。本轮改动已提交并推送到 `main`（`5a3aab6`）。

## 桌面版安装器

`install.cmd` 调用 Windows PowerShell 5.1 运行 `install.ps1`。安装器要求用户从当前 Claude Desktop 的 **Edit config** 获取并粘贴配置文件完整路径，不搜索同名文件。检查进程退出后，默认将脚本复制到 `%LOCALAPPDATA%\Claude`，用户可指定其他目录；随后备份配置，更新 `mcpServers.desktop` 并回读。CLI 插件目录不参与安装。README 已补充安装和回退步骤。

在本机 Windows PowerShell 5.1 解析安装器并用临时配置测试。通过 `install.cmd` 实测运行中的 Claude 会阻止写入。替换和新增配置的测试仅模拟进程已退出，覆盖安装路径、重复安装、备份逐字节校验、UTF-8 BOM、其他设置原样保留及无效配置拒绝。默认安装位置改为 `%LOCALAPPDATA%\Claude`、并取消配置自动发现后，需在下次原生 PowerShell 会话重跑默认路径和拒绝路径用例。

## 下一步

本轮 diff 已审阅并提交、推送（`5a3aab6`）。Windows PowerShell 5.1 语法检查与 `claude plugin validate .` 已复跑通过，`claude --plugin-dir .` 试加载待复跑。桌面版插件已在本机安装，记事本读写、滚动、屏幕模式和前台校验已初步实测；在 Cowork 会话复核、多行粘贴和 CLI 回焦仍待做。若部署不允许插件安装，可按 README 运行安装器。具体用例见 [阶段计划](plans/00-overview.md)。

## 可选文件索引

无。后续对外发布时再评估变更日志，需要独立交接或签收时再评估验收文档。

## 关键决策

一套源码、两种安装入口。窗口模式默认启用，全屏显式启用。暂缓 Windows 后台输入。理由和复议条件见 [DECISIONS.md](DECISIONS.md)。

## 已知问题与风险

`Send-Paste` 仅尝试恢复剪贴板原有文本，图片、文件和其他格式无法完整恢复。拖拽中前台切换后的鼠标释放行为，以及全屏批处理中的焦点变化，需用专门用例复核。

`desktop_finish` 的回焦逻辑针对已记录的终端窗口。桌面版直接接入时，配置本身不会加载 CLI 收尾钩子。具体限制以 [README.md](../README.md) 中的安装和使用说明为准。

## 常用命令

在项目根目录用 `git status --short --branch` 和 `git diff --check` 核对变更。在本机 Windows 用 `claude plugin validate .` 校验插件，再用 `claude --plugin-dir .` 试加载。PowerShell 解析命令见 [CLAUDE.md](../CLAUDE.md)。
