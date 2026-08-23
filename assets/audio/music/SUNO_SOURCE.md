# 《万代国·天阙初明》

为“万代国”制作的东方幻想帝国场景音乐，设定为王都黎明：庄严、苍茫、神秘，并带有克制的希望感。

- 主版 A：Suno 页面标称 2:51；本地母带实际可解码 3:26.760
- 备选版 B：Suno 页面标称 3:16；本地母带实际可解码 3:26.952
- 类型：纯器乐，中国风电影管弦 / 游戏主城与王国地图氛围
- 核心音色：编钟、战鼓、笙、箫、古筝、二胡、弦乐与圆号

Suno 页面：

- A：https://suno.com/song/2ebbebd5-9b72-4949-b794-f48edf6f3583
- B：https://suno.com/song/65abc19b-c8dd-4131-8731-aff309932bf8

生成提示词：

> instrumental cinematic Chinese fantasy, imperial capital at dawn, majestic, ancient, solemn, mysterious, restrained hope, orchestral guofeng, bronze bells, deep war drums, sheng, xiao flute, guzheng, erhu, sweeping strings, French horns, 68 BPM, D minor to F major, misty quiet intro, gradual grand theme, no vocals, no EDM, seamless game-world loop

如用于商业项目，请先确认当前 Suno 方案的商业使用授权；免费方案通常不包含商业使用权。

游戏内处理版：

- `wandai_tianque_menu_loop.ogg`：取 B 版 0.450–205.000 秒，保留黎明引子；约 -16 LUFS。
- `wandai_tianque_battle_loop.ogg`：取 A 版 29.448–191.411 秒，跳过慢速前奏和收束尾声；约 -16 LUFS。
- 两版均以约 65.2 BPM 对齐两小节（7.362 秒）交叉淡化；首次播放保留开场，后续从 7.362 秒循环。
- 可运行 `scripts/tools/prepare_suno_music.ps1` 复现处理，来源 MP3 始终保留不改。

来源 MP3 的 VBR 时长头与实际可解码时长不一致；所有剪辑点均以 FFmpeg 完整解码后的时间轴为准。
