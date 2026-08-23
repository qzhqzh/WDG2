# WDG2 数据路由

`data/` 是运行时内容的唯一事实来源。文档讲“为什么”，JSON 决定游戏“实际做什么”。

| 文件 | 权威内容 | 主要关联键 |
| --- | --- | --- |
| `scenarios.json` | 可玩时层、路径、人物、纪元锚、出怪裂隙、时代建筑表、史料来源 | `id`、`period_id`、`spawn_rift`、`building_roster[]` |
| `buildings.json` | 建筑数值、时代归属、放置规则、弹道、特效、图集切片、档案 | `id`、`scenario_id` |
| `enemies.json` | 敌人基础数值、特性和方向动画 | `id` |
| `waves.json` | 波次编排与奖励 | `enemy_id` |
| `roguelike_choices.json` | 波后抉择与效果 | `effects.*` |
| `campaign_chapters.json` | 战役章节与解锁 | `id`、`period_id` |
| `civilization_tree.json` | 细粒度文明树与历史介绍 | `period_id` |
| `story_archive.json` | 剧情档案与解锁阅读 | `id`、`chapter_id` |

## 核心路由

```text
civilization_tree.period_id
        ↓
scenarios.period_id → scenarios.id
        ↓                    ↓
building_roster[]       人物 / 场景 / 纪元锚 / 出怪裂隙 / sources
        ↓
buildings.id → scenario_id + visual.texture + visual.region
```

时代建筑不得通过改名复用：每座正式建筑拥有独立 `id` 和 `scenario_id`。通用战斗机制可以共享代码，但档案、视觉、数值与武器语义必须在数据层明确。

## 查询与校验

使用 `scripts/tools/content_query.gd` 查询 `list`、`scenario`、`building` 或 `assets`。新增内容后运行 `scripts/tests/content_structure_regression_test.gd`，它会检查时代归属、ID 唯一性、史料边界、图集切片和文档路由。
