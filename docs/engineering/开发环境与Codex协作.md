# 开发环境与 Codex 协作

## 引擎

- Godot 4.7.2 stable（Standard / GDScript）
- 渲染器：GL Compatibility
- Windows 便携版可放在 `.tools/godot-4.7.2/`；`.tools/` 不进入版本控制

项目根目录提供两个固定版本入口：

- `启动游戏-Godot4.7.2.cmd`：直接运行游戏。
- `打开编辑器-Godot4.7.2.cmd`：使用正确版本打开编辑器。

不要使用仓库中遗留的 Godot 4.3 打开本项目。项目文件和 Godot MCP 以 4.7.2
为基准，4.3 读取 4.7 项目缓存时可能在启动阶段崩溃。`project.godot` 的
`config/features` 已固定为 `4.7`，但 Windows 仍可能沿用旧版编辑器的文件关联，
因此日常开发统一从上述脚本进入。

## Godot MCP Bridge

项目内插件位于 `addons/godot-mcp/`。

- 插件：Godot MCP Bridge 1.0.0
- 上游：https://github.com/letsagents/godot-mcp
- 安装时上游提交：`e5716d5959bb78f319e8e6c5c9e6a89e630d2030`
- 许可证：MIT
- 本机端口：`127.0.0.1:6510`

插件已经在 `project.godot` 的 `[editor_plugins]` 中启用，并自动注册
`McpRuntime` autoload。不要手工重复添加该 autoload。

## 新开发机配置

需要 Node.js 20 或更高版本。安装 MCP 服务端：

```powershell
npm install -g @letsagents/godot-mcp@1.0.0
```

在 Codex 中注册本地服务：

```powershell
codex mcp add godot-mcp --env GODOT_MCP_BRIDGE_PORT=6510 -- godot-mcp
```

打开 Godot 编辑器后，确认本机 `6510` 端口正在监听。Codex MCP 工具列表在新建
任务或刷新客户端后加载，写入配置不会让已经运行的任务热加载新工具。

## 协作开发循环

1. Codex 修改脚本、场景或资源。
2. 刷新 Godot 文件系统并读取静态诊断。
3. 通过 MCP 启动游戏。
4. 读取运行错误、场景树、节点状态和画面截图。
5. 模拟输入验证核心流程，修复后再次运行。

所有持久化改动仍通过 Git 审查；MCP 的运行时属性修改仅用于诊断和快速试验。
