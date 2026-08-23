# 出怪裂隙素材路由

裂隙是场景中的可交互入口，不是环境母图的一部分。运行时配置位于 `data/scenarios.json → spawn_rift`，负责素材、比例、落点偏移、能量色、点击半径和临时抠像开关。

| 时层 | 裂隿名 | 运行时素材 | 入口语义 | 背景处理 |
| --- | --- | --- | --- | --- |
| 龙骨异梦 | 零号裂隙 | [`dragonbone/spawn-rift-v1.png`](dragonbone/spawn-rift-v1.png) | 模拟层破口 | 原生透明 |
| 长安万声 | 断简裂隙 | [`tang/spawn-rift-v1.png`](tang/spawn-rift-v1.png) | 路网删改口 | 原生透明 |
| 宝船新都 | 失度裂隙 | [`ming/spawn-rift-v1.png`](ming/spawn-rift-v1.png) | 工序断层 | 开发期近白底材质抠像 |

三者都在整备期低频呼吸、开波时蓄能、每次出怪时产生青色脉冲。敌人由半透明缩放状态凝成，因此视觉上明确是“穿过入口”，而不是从屏幕外平移进场。点击裂隙可在“本卷”档案查看叙事解释、史实语境和证据边界。

明代 `v1` 保留了生成稿的近白棋盘底，运行时以 `assets/shaders/rift_matte_key.gdshader` 只抠除高亮中性色。正式美术冻结前应重制为真 RGBA；当前文件不能作为后续透明素材的制作模板。
