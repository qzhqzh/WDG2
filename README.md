# WDG2

Godot 4.3 单人经营构筑塔防肉鸽纵切。

当前可从产品界面完整经历：

`主菜单 → 文明选择 → 10 波准备/战斗/选卡 → 第 5/10 波 Boss → 胜负结算 → 同种子或新种子重开`

## 当前内容

- 2 个文明：逐猎部落、钢炉公社
- 13 个建筑
- 10 个敌人，其中 2 个机制型 Boss
- 10 波与 36 个有效构筑选择
- 固定主路径、4 个离散拦截位、敌人攻击阻挡、支援修复
- 每波文明主动能力
- 配置校验、确定性种子、统一会话重置

当前使用几何占位素材，属于可验证纵切，不是可直接上架的成品。

## 运行

使用 Godot 4.3 打开本目录，运行 `project.godot`。

命令行：

```bash
godot --path .
```

## 验证

```bash
godot --headless --path . --editor --quit
godot --headless --path . res://tests/smoke_test.tscn
godot --headless --path . res://tests/full_run_test.tscn
godot --headless --path . res://tests/balance_run_test.tscn
godot --headless --path . res://tests/balance_industrial_test.tscn
```

- `smoke_test`：配置、同种子选择、拦截建造/攻击、重置。
- `full_run_test`：快速验证 10 波、双 Boss、选择、胜利与第二文明重开。
- 两个 `balance` 测试：按真实时间运行敌人移动、攻击与 Boss 机制，验证两套基线构筑。

## 动态内容

基础内容入口是 `data/content_manifest.json`。

外部内容放在 Godot 的 `user://content_packs`：

- `.json`：增量提供 `civilizations`、`buildings`、`enemies`、`waves`、`choices`、`localization`。
- `.pck` / `.zip`：提供 JSON 中引用的贴图、声音等 Godot 资源；只挂载新增路径，不覆盖基础文件。

内容使用稳定 `id`，显示文本使用 `name_key` / `description_key`，并保留 fallback。可选素材字段：

```json
{
  "visual": {
    "icon": "res://my_pack/icons/example.png",
    "texture": "res://my_pack/sprites/example.png",
    "portrait": "res://my_pack/portraits/example.png",
    "tint": "#E9A83A"
  },
  "audio": {
    "attack": "res://my_pack/audio/attack.ogg",
    "hit": "res://my_pack/audio/hit.ogg"
  }
}
```

缺少素材时继续使用统一占位表现；断裂规则引用和重复 ID 会阻断开始游戏并显示错误。

## 产品与技术文档

- `PRODUCT.md`：当前产品边界和可售验收线。
- `DESIGN.md`：视觉、布局与交互规范。
- `docs/00_Product/肉鸽竞品与WDG2执行规格.md`：竞品结论与差距。
- `docs/00_Product/可售版本差距与排期.md`：剩余商业化工作。
- `docs/04_Tech/可插拔内容架构.md`：内容、会话、效果和存档边界。
