# WDG2 素材路由

所有运行时素材从本目录进入项目。文件名使用英文小写语义名和版本号，人物/场景按稳定 ID 分组；Godot 生成的 `.import` 不手工编辑。

```text
assets/
├─ art_direction/        # 画风锚点与目标画面，仅作参考
├─ scenarios/<id>/       # 各时层环境母图
├─ portraits/            # 人物立绘
├─ sprites/
│  ├─ buildings/<era>/   # 时代专属建筑图集
│  ├─ cores/             # 纪元锚
│  ├─ enemies/           # 敌人序列帧
│  ├─ rifts/<era>/       # 时代专属出怪裂隙
│  └─ projectiles/       # 弹道基础贴图
├─ textures/terrain/     # 可复用地表纹理
├─ audio/
│  ├─ music/             # 菜单与战斗音乐
│  ├─ ambience/          # 环境层
│  └─ sfx/               # 操作、战斗与结算音效
└─ vfx/                  # 独立特效资源
```

## 主要入口

- 三时层生成记录：[`scenarios/ASSET_PROVENANCE.md`](scenarios/ASSET_PROVENANCE.md)
- 建筑图集切片表：[`sprites/buildings/README.md`](sprites/buildings/README.md)
- 出怪裂隙表：[`sprites/rifts/README.md`](sprites/rifts/README.md)
- 音频说明：[`audio/README.md`](audio/README.md)
- Suno 来源：[`audio/music/SUNO_SOURCE.md`](audio/music/SUNO_SOURCE.md)
- 运行时素材查询：`content_query.gd -- assets <scenario_id>`

## 命名与版本

- 场景目录使用 `scenario_id`，例如 `scenarios/tang_changan/`。
- 单图使用 `<semantic-name>-v<major>.png`，例如 `tang-route-archive-v1.png`。
- 图集使用 `<domain>-atlas-v<major>.png`；切片矩形记录在 `data/buildings.json`，不另建重复配置。
- 仅修透明边、色偏或压缩时可保留 major；构图或轮廓变化必须升级 major 并先并存验证。
- 源文件或生成提示不进入运行时目录时，也必须在 provenance 文档留下可追溯记录。

## 新素材验收

检查透明背景、缩略图辨识度、时代器物边界、与道路/单位的层级关系、1920×1080 实机可读性，以及许可证或生成来源。完成后再登记到数据文件并运行视觉截图测试。
