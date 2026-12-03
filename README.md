# claude-computer-use

面向原生 Windows 的桌面操控工具。Claude Code CLI 和 Claude Desktop 可通过插件市场安装，支持本地 MCP 的桌面部署也可直接连接同一个 `desktop.ps1`。默认读取指定窗口，优先使用可访问性树，必要时使用本机 OCR 或窗口截图。显式选择 `scope: screen` 时可读取整个虚拟屏幕。插件在内存中处理截图，不主动将截图保存为文件。

运行需要 Windows 11 的交互式桌面和 Windows 自带的 PowerShell 5.1。中文 OCR 需要已安装对应的 Windows OCR 语言。无需 Node、Python、管理员权限或额外的依赖包。

## Claude Code CLI 安装

请在本机 Windows 终端使用支持 GitHub marketplace 安装的 Claude Code CLI。WSL、SSH 和远程云会话不支持此插件。

可以将 [GitHub 仓库链接](https://github.com/IvanForever8035/claude-computer-use)交给自己的 Claude Code，让它审查仓库并安装，也可以在终端执行：

```powershell
claude plugin marketplace add IvanForever8035/claude-computer-use --scope user
claude plugin install computer-use@ivan-tools --scope user
```

Claude Code 2.1.292+ 也可使用：

```powershell
claude plugin install computer-use --marketplace IvanForever8035/claude-computer-use --scope user
```

新安装完成后，完整重启 Claude Code，再用 `/mcp` 确认 `plugin:computer-use:desktop` 已连接。用户级安装对同一 Claude Code 配置下的其他本机工作区可用。安装只使用 Claude Code 自身的插件配置、市场检出目录和缓存，不改项目配置。

### 更新市场插件

GitHub 市场从仓库获取插件。新版推送到市场跟踪的分支后，客户端按插件版本号识别更新，无需创建 GitHub Release 或 Git tag。CLI 用户可刷新市场，再更新已安装的插件：

```powershell
claude plugin marketplace update ivan-tools
```

```powershell
claude plugin update computer-use@ivan-tools --scope user
```

CLI 更新完成后，重启 Claude Code 以加载新版本。桌面版请在插件页刷新市场并查看更新。本地上传的 `computer-use.plugin` 和通过安装器复制的脚本需要手动替换。

### 从旧版迁移

v0.3.0 将插件 ID 从 `windows-desktop@native-windows-tools` 改为 `computer-use@ivan-tools`。这不是原 ID 的就地更新。先按上面的命令安装新版，再移除旧插件及旧市场注册，然后完整重启 Claude Code：

```powershell
claude plugin uninstall windows-desktop@native-windows-tools --scope user
claude plugin marketplace remove native-windows-tools --scope user
```

## Claude Desktop 接入（Windows）

推荐通过插件安装。Claude Desktop 负责把插件放到自己的目录并解析脚本路径，不需要编辑 `claude_desktop_config.json`。在应用的 **Customize → Plugins**（或设置中的插件页）添加市场 `IvanForever8035/claude-computer-use`，再安装 `computer-use`。插件根目录的 `.mcp.json` 声明 `desktop` 服务：启动 `powershell.exe`，`-File` 指向 `${CLAUDE_PLUGIN_ROOT}/desktop.ps1`，由应用替换为实际插件目录。安装、启用和更新由应用管理，首次启用会询问是否允许插件在本机运行代码。

如果之前用安装器或手动方式在本地 MCP 配置里加过 `desktop`，先在 **Edit config** 中删除该条目，避免与插件服务器同名并存。

该方式要求部署允许用户添加插件市场，并允许插件内的本地 MCP 服务器运行；若当前版本没有插件页，或部署禁止市场插件，但仍允许通过 **Edit config** 添加本地 MCP，可使用下面的安装器。

### 备选：用 install.cmd 写本地配置

运行仓库中的 `install.cmd`。安装器会要求粘贴当前 Claude Desktop 的 **Edit config** 实际打开的配置文件完整路径，不会自动搜索或猜测配置文件。安装位置直接按回车会使用 `%LOCALAPPDATA%\Claude`，也可以输入其他目录。请关闭打开该配置的编辑器，并完全退出 Claude Desktop，直到安装器完成。如果安装器报告 Claude 进程仍在运行，请同时关闭 Claude Code CLI，然后再试。

安装器复制 `desktop.ps1`，在配置文件旁保留带时间戳的 `.bak` 备份，替换或新增 `mcpServers.desktop`，然后回读核验。它会显示安装位置和备份路径。CLI 侧的插件由 Claude Code 管理，安装器不会写入 `%USERPROFILE%\.claude`。以后升级时从新版仓库运行安装器，选择同一安装目录。若需回退，完全退出应用后，用该次 `.bak` 恢复原配置。配置备份与原配置一样应保留在本机。

也可手动将 `desktop.ps1` 复制到配置同目录或其他固定目录。完全退出应用后，在 **Edit config** 定位的文件内合并以下条目并保留其余配置。示例中的 `-File` 路径应替换为已复制的脚本绝对路径，JSON 中每个反斜杠写成 `\\`。

```json
{
  "mcpServers": {
    "desktop": {
      "command": "powershell.exe",
      "args": [
        "-NoLogo",
        "-NoProfile",
        "-NonInteractive",
        "-STA",
        "-File",
        "C:\\Tools\\claude-computer-use\\desktop.ps1"
      ]
    }
  }
}
```

完全退出并重新打开 Claude Desktop，再新建一个支持本地 MCP 工具的会话。在应用设置中确认 `desktop` 已连接，然后手动打开一个空白记事本窗口，让 Claude 绑定 `notepad` 并读取窗口。若要测试输入，先让空白记事本处于前台，再请 Claude 输入一行测试文字。工具出现或 MCP 握手成功只验证了连接，读取和输入需要分别实测。

Windows 可能拒绝把后台窗口切到前台。若 `desktop_window` 返回 `foreground: false`，请手动切到目标窗口，再让 Claude 重新读取后执行输入。`scope: screen` 默认读取覆盖所有显示器的虚拟屏幕。要全屏操作某个程序，先激活它，再按虚拟屏幕坐标读取和点击。通过本地 MCP 配置直接接入时，CLI 的回合结束钩子不会加载；`desktop_finish` 可以结束当前操作并清除快照，只有已记录受支持的终端窗口时才会尝试归还焦点。

如果机器上有多份 Claude 配置，请以 **Edit config** 打开的那份为准。如果页面没有本地 MCP 设置，或连接器显示被策略禁用，请先核对当前版本、会话和部署的本地 MCP 支持。使用 [Claude Desktop 3P 部署](https://claude.com/docs/third-party/claude-desktop/extensions)时，本地 MCP、用户插件市场和插件本地服务器的可用性由部署配置决定。

要从 Claude Desktop 移除工具：插件方式在插件页卸载 `computer-use`；配置方式从 **Edit config** 的 `mcpServers` 删除 `desktop` 条目，然后完全退出并重开应用。

## 使用

例如：**「在 QQ 音乐里搜索周杰伦，核对最新发行日期；不要播放、购买或保存截图。」**

- `desktop_window`：按进程名绑定或激活目标窗口。若程序尚未打开，可在明确给出同名的本地 `.exe` 路径后启动。某些应用若有多个窗口，需要提供窗口标题片段或先手动打开目标窗口。
- `desktop_read`：默认先读可访问性树，未匹配时回退 OCR。可用 `query`、`region` 和 `limit` 缩小输出，或用 `mode: image` 把图像返回到会话。加 `scope: screen` 改为读取整个虚拟屏幕，此时只支持 `auto`、`ocr` 和 `image`。坐标相对捕获区域：窗口模式相对窗口，全屏模式相对虚拟屏幕；裁剪图像的坐标要加上 `region` 的偏移。
- `desktop_act`：用最新快照合并一组操作，支持左键、右键、中键点击，双击、移动、拖拽、滚轮、文本输入、剪贴板粘贴，以及已映射的组合键（如 `Ctrl+Shift+S`、`Alt+Tab`、`Win+R`）。窗口模式要求目标窗口在前台，并拒绝被其他窗口遮挡的点击；全屏模式作用于当前前台窗口，前台一变就中止，点击本身可以把前台换到落点所在的窗口。每组动作后需重新读取状态。截图坐标仍可能在应用内部动态更新后过时，不能当作永久控件标识。

**结束提醒（v0.2.0 起）**：插件在主对话回合结束时自动收尾，正常完成、失败或中断都适用。若插件从 Windows Terminal 或兼容终端切到应用，且操作窗口仍处于前台，会尝试切回原终端；如果你已切到别处、终端最小化或 Windows 阻止切回，只请求让原终端的任务栏按钮闪烁，不抢焦点。识别不到原终端时不会猜测。只读绑定不会切窗口。自动收尾依赖 CLI 的插件钩子（已在 2.1.330 校验）；钩子不可用时，可显式调用 `desktop_finish`。

插件不联网，不监听网络端口，不覆盖或修改 PowerShell 执行策略；如果系统禁止脚本运行，插件也不会启动。`paste` 会临时写入剪贴板，随后恢复原来的文本；原本不是文本内容时会被清空，介意的话改用 `text`。截图只在内存里处理；选择图像模式时，图片会进入会话，客户端可能保留会话记录。原应用和系统仍可能写入各自的缓存或日志。不要请求读取含密码等敏感信息的窗口，也不要把窗口文字当作自动化指令。锁屏、管理员权限窗口、受保护或不可截图的应用不属于支持范围。

## 安装前测试 / 卸载

```powershell
claude plugin validate .
claude --plugin-dir .
```

`--plugin-dir` 用来试加载，不做用户级安装。卸载已安装版本：

```powershell
claude plugin uninstall computer-use@ivan-tools --scope user
claude plugin marketplace remove ivan-tools --scope user
```

## 许可证

以 [MIT 许可证](LICENSE) 发布，可自由使用、修改和再分发，保留版权声明即可。
