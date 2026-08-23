# WDG2｜万代文明谱

一款以“历史不止一条被留下的叙事”为主题的多纪元文明防守肉鸽。当前开发探索版包含三个可玩纵向切片：龙骨异梦、长安万声、宝船新都。

## 快速入口

- 启动游戏：双击 `启动游戏-Godot4.7.2.cmd`
- 打开编辑器：双击 `打开编辑器-Godot4.7.2.cmd`
- 文档总路由：[`docs/README.md`](docs/README.md)
- 素材总路由：[`assets/README.md`](assets/README.md)
- 数据总路由：[`data/README.md`](data/README.md)
- 内容查询工具：[`scripts/tools/content_query.gd`](scripts/tools/content_query.gd)

## 查询内容

在项目根目录运行：

```powershell
.\.tools\godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://scripts/tools/content_query.gd -- list
.\.tools\godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://scripts/tools/content_query.gd -- scenario tang_changan
.\.tools\godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://scripts/tools/content_query.gd -- building TangCrossbowTerrace
.\.tools\godot-4.7.2\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://scripts/tools/content_query.gd -- assets ming_longjiang
```

任何新增时代都必须同时接入场景、建筑、素材来源与回归验证。完整流程见 [`docs/engineering/内容与素材管线.md`](docs/engineering/内容与素材管线.md)。
