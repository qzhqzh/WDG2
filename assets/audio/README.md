# WDG2 音频资产说明

当前音频包定位为“古朴器物、绘卷空间、时潮压迫感”，由 Suno 场景音乐和项目自制程序化音效两部分组成。

- 默认菜单/整备音乐：`music/wandai_tianque_menu_loop.ogg`，由 Suno《万代国·天阙初明》B 版制作。
- 默认战斗音乐：`music/wandai_tianque_battle_loop.ogg`，由 A 版跳过环境化前奏后制作。
- 两个 `.mp3` 文件仅作为再次编码前的来源母带保留；游戏和发行包不直接加载它们。
- Suno 页面、提示词、时长和授权提醒见 `music/SUNO_SOURCE.md`。商业发行前必须确认生成这些曲目时所用 Suno 套餐具备商业使用权。
- 其余环境声与音效不包含第三方录音或采样，均由 `scripts/tools/generate_audio_assets.py` 使用振荡器与确定性噪声生成。
- `history_in_the_river.wav` 与 `first_fire_defense.wav` 保留为离线回退配乐，不再默认播放。
- `scripts/tools/prepare_suno_music.ps1` 会从来源 MP3 重建响度统一、带两小节交叉淡化的 OGG 循环。
- 程序化素材的生成参数固定，重新运行脚本可以得到一致资产，也不会覆盖 Suno 母带或处理版 OGG。

目录约定：

- `music/`：Suno 来源母带、游戏化循环、来源说明与程序化回退配乐。
- `ambience/`：绘卷世界中的风、余烬和空间底噪。
- `sfx/`：UI、卡牌、波次、建造、弹道、敌人、胜负反馈。

后续如果引入外部录音或付费素材，必须在本文件追加来源网址、作者、许可证、下载日期和修改记录。
