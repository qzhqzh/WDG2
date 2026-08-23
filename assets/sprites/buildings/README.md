# 时代建筑图集路由

三张开发图集均为 1254×1254 的 2×2 透明 PNG，每格 627×627。权威切片和数值仍在 `data/buildings.json`；本表用于人眼查找与美术交接。

| 时层 | 左上 `[0,0]` | 右上 `[627,0]` | 左下 `[0,627]` | 右下 `[627,627]` | 图集 |
| --- | --- | --- | --- | --- | --- |
| 龙骨异梦 | 龙骨横栅 `DragonboneRoadblock` | 树冠猎台 `CanopyHuntingStand` | 绳索抛石架 `SlingStoneRig` | 余烬哨坛 `EmberWatchpost` | [`dragonbone/building-atlas-v1.png`](dragonbone/building-atlas-v1.png) |
| 长安万声 | 鹿角木拒 `TangAntlerBarricade` | 坊门望楼 `TangWardWatchtower` | 旋风砲 `TangTractionTrebuchet` | 伏远弩台 `TangCrossbowTerrace` | [`tang/building-atlas-v1.png`](tang/building-atlas-v1.png) |
| 宝船新都 | 船材拒栅 `MingTimberBarricade` | 河埠望楼 `MingWharfWatchtower` | 吊索抛石架 `MingWinchStoneRig` | 火铳望台 `MingFireLanceBattery` | [`ming/building-atlas-v1.png`](ming/building-atlas-v1.png) |

道路拒栅的原始长轴统一按图集水平方向制作；运行时依据所在道路切线旋转 90°，确保感官上横截道路。图标、场上 Sprite 与档案图都从同一 AtlasTexture 切片生成。
