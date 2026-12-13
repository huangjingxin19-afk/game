# 森林章音效接入说明

对应 [音效制作清单](../../折纸解谜-音效与音乐清单.md) 的 6 条优先音效。素材已放入 `game/assets/fold_audio/`，**已接入游戏，尚未在手机上试听**。

## 1. 交付素材

全部为单声道 48 kHz、16-bit PCM WAV，去头部静音、尾部升余弦淡出、带 TPDF 抖动。

| 文件 | 音效 | 实测时长 | 峰值 | 频谱重心 | cue 名 |
| --- | --- | ---: | ---: | ---: | --- |
| `wood_block.wav` | 倒木碰撞 | 140 ms | −11.5 dBFS | 3178 Hz | `wood_block` |
| `paper_layer.wav` | 切换纸层 | 95 ms | −11.5 dBFS | 5701 Hz | `paper_layer` |
| `plate_press.wav` | 压板下沉 | 155 ms | −13.5 dBFS | 687 Hz | `plate_press` |
| `vine_travel.wav` | 藤蔓传导 | 392 ms | −12.5 dBFS | 5021 Hz | `vine_travel` |
| `log_sink.wav` | 倒木沉降 | 327 ms | −11.5 dBFS | 1689 Hz | `log_sink` |
| `paper_undo.wav` | 撤销 | 140 ms | −11.5 dBFS | 5493 Hz | `paper_undo` |

时长全部落在清单区间内。头部静音 ≤0.31 ms，尾端 −90 dB，无削波。

[声谱图质检图](sfx-spectrograms.png) 每行一条，上半波形、下半声谱图（对数频率，上方为高频）。

## 2. 接入与验证

Godot 4.7.2 已生成 WAV 导入配置，压缩模式为 2。[GameAudio](../../game/presentation/game_audio.gd) 使用 8 路音效播放器，本批素材沿用棋盘音效的 −11 dB，保留素材内相对响度。

在仓库根目录运行专项验证。第二条命令使用独立存档和真实棋盘，检查事件与音效总线输出。

~~~sh
godot --headless --path game --audio-driver Dummy --script res://tests/check.gd -- --audio-only
godot --path game --resolution 430x820 --audio-driver Dummy --script res://tests/sfx_check.gd
~~~

## 3. 触发点

- [游戏手势](../../game/scenes/game.gd)在明确松手且规则返回 wall 时播放 wood_block。拖动预览、取消、出界或空洞不播放。
- 手动切换纸层成功时播放 paper_layer。恢复自动选纸保持静音。撤销成功播放 paper_undo。
- [机关播放器](../../game/presentation/mechanism_player.gd)通过可选回调发送三段音效，与[藤蔓绘制](../../game/presentation/vine_art.gd)共用触发进度。进入演出时播放 plate_press，进度 0.16 播放 vine_travel，进度 0.60 播放 log_sink，约为 0、138、516 ms。按整组机关播放一次，取消演出不再触发后续声音。

## 4. 互斥与验收

- 撤销只播撤销声，不播机关声；黄纸离开压板不播关门声。
- 第 8 关常规路线用黄纸压板，不会产生目标声。其他布局若由目标纸压板，可能叠加约 700 ms 的 `ui_goal_match.wav`。
- 验收顺序：第 4 关听碰墙 → 第 7 关听切层和裁剪 → 第 8 关听完整开路 → 连续撤销三次检查是否刺耳。
- 接入后用手机扬声器和耳机分别试听。保留静音时的视觉反馈。

## 5. 重新生成

在仓库根目录运行，只依赖 numpy：

```sh
python game/tools/forest_sfx.py                                    # 写入 game/assets/fold_audio/
python game/tools/forest_sfx.py <输出目录> --sheet <png路径>        # 另出声谱图
```

随机种子固定为 20261213，同一 numpy 版本下重复运行得到逐字节一致的文件。脚本会覆盖同名 WAV。

## 6. 本批未覆盖

- 三主题裁刀 3 条已接入，接入说明见 [theme-cutter-sfx-integration.md](theme-cutter-sfx-integration.md)。
- 「试听后补」3 条、界面与教学 7 条已制作，接入说明见 [ui-sfx-integration.md](ui-sfx-integration.md)。
- 三主题独立 BGM 3 首已制作，接入说明见 [theme-bgm-integration.md](theme-bgm-integration.md)。
- 后续机关候选 6 条仍待排期。
