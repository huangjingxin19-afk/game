# 森林章音效接入说明

对应 [音效制作清单](../../折纸解谜-音效与音乐清单.md) 的 6 条优先音效。素材已放入 `game/assets/fold_audio/`，**尚未接入代码，也未在真机试听**。

行号按提交 `0b06d18`。接入前请核对当前代码，文件可能已经变动。

## 1. 交付素材

全部为单声道 48 kHz、16-bit PCM WAV，去头部静音、尾部升余弦淡出、带 TPDF 抖动。

| 文件 | 音效 | 实测时长 | 峰值 | 频谱重心 | 建议 cue 名 |
| --- | --- | ---: | ---: | ---: | --- |
| `wood_block.wav` | 倒木碰撞 | 140 ms | −11.5 dBFS | 3178 Hz | `wood_block` |
| `paper_layer.wav` | 切换纸层 | 95 ms | −11.5 dBFS | 5701 Hz | `paper_layer` |
| `plate_press.wav` | 压板下沉 | 155 ms | −13.5 dBFS | 687 Hz | `plate_press` |
| `vine_travel.wav` | 藤蔓传导 | 392 ms | −12.5 dBFS | 5021 Hz | `vine_travel` |
| `log_sink.wav` | 倒木沉降 | 327 ms | −11.5 dBFS | 1689 Hz | `log_sink` |
| `paper_undo.wav` | 撤销 | 140 ms | −11.5 dBFS | 5493 Hz | `paper_undo` |

时长全部落在清单区间内。头部静音 ≤0.31 ms，尾端 −90 dB，无削波。

[声谱图质检图](sfx-spectrograms.png) 每行一条，上半波形、下半声谱图（对数频率，上方为高频）。

## 2. 导入

**本次没有提交 `.import` 文件**：制作机没有安装 Godot，无法生成。首次用 Godot 4.7.2 打开工程时会自动为这 6 个 WAV 生成 `.import`（含 uid 和内容哈希），**生成后请与 WAV 一起提交**，与现有素材保持一致。不要手写 `.import`。

现有素材的 `.import` 使用 `compress/mode=2`，导入后确认新文件一致。

## 3. 登记到 EFFECTS

`game/presentation/game_audio.gd` 第 9–17 行的 `EFFECTS` 字典追加 6 条：

```gdscript
&"wood_block": [preload("res://assets/fold_audio/wood_block.wav"), -11.0],
&"paper_layer": [preload("res://assets/fold_audio/paper_layer.wav"), -11.0],
&"plate_press": [preload("res://assets/fold_audio/plate_press.wav"), -11.0],
&"vine_travel": [preload("res://assets/fold_audio/vine_travel.wav"), -11.0],
&"log_sink": [preload("res://assets/fold_audio/log_sink.wav"), -11.0],
&"paper_undo": [preload("res://assets/fold_audio/paper_undo.wav"), -11.0],
```

音量统一 −11 dB，与现有棋盘音效一致。**相对电平已经做进文件**（压板比其余低 2 dB、藤蔓低 1 dB），不要再单独补偿。

SFX 池已是 8 路（`SFX_POOL_SIZE := 8`），本批不需要扩容。

## 4. 触发点

### wood_block · 倒木碰撞

位置：`game/scenes/game.gd` `_touch()` 第 492–501 行的松手分支。

条件：`accepted` 为真（有明确折叠方向并松手）、`candidate` 非空、`candidate.valid` 为假、且 `candidate.reason == "wall"`。此时播放一次，替代后续的普通无效声。

- `fold_rules.gd` 有两处产生 `"wall"`：第 74 行（命中 `wall_edges`，带 `blocked_edge`）和第 81 行（命中有效格障碍，带 `blocked_cell`）。两者都算撞倒木。
- `reason` 为 `"hole"`、`"out_of_bounds"`、`"turn_blocked"`、`"invalid_exit"` 时**不播**，留给后续的 `fold_invalid.wav`。
- 轻点、主动取消（第 486 行）、拖出棋盘（第 523 行 `_cancel(true)`）保持静音。
- 拖动中的文字提示已经在 `_show_gesture()` 第 541–556 行，音效只在松手时补。

### paper_layer · 切换纸层

位置：`game.gd` `_select_paper()` 第 232 行。

条件：`paper != Rules.AUTO` 时播放一次，加在现有的 `if paper != Rules.AUTO:` 块内即可。

自动恢复选纸（第 506 行 `_select_paper(Rules.AUTO)`）保持静音。

### plate_press / vine_travel / log_sink · 藤蔓演出三段

位置：`game/presentation/mechanism_player.gd` 的 `"vine"` 分支，第 62–71 行。

**现状**：该分支只推进 `board.vine.phase`（每帧 `+= delta / 0.86`，总长 0.86 秒），**不调用 `frame` 回调**——`frame` 只在 `"fold"` 分支被调用。所以藤蔓演出目前完全没有声音。

**建议接法**：给 `play()` 增加一个可选的 `on_cue: Callable` 参数，播放器仍然只做表现、不直接持有音频；`game.gd` 第 606 行的调用处传入 `game_audio.play_cue`。在 vine 分支按 phase 阈值各触发一次：

| cue | 触发条件 | 相对时间 | 对应画面（`vine_art.gd`） |
| --- | --- | ---: | --- |
| `plate_press` | 进入 vine 分支时（phase = 0） | 0 ms | 第 39 行 `press = smoothstep(0.0, 0.22, t)`，石板压下 0–189 ms |
| `vine_travel` | phase ≥ 0.16 | 约 138 ms | 第 57 行光点 `(t-0.16)/0.46`，移动 138–533 ms |
| `log_sink` | phase ≥ 0.60 | 约 516 ms | 第 18 行 `depth = smoothstep(0.60, 1.0, phase)`，下沉 516–860 ms |

注意事项：

- 用阈值比较加布尔标记，保证每段只响一次。**不要按 `step.indices` 的墙段数循环播放**——同一折开启多段墙时整组只响一次。
- 取消演出（`cancel()` 第 8 行）会 `board.vine.reset()`，此时不补播。
- 教学循环和读档恢复不经过 `play()`，天然不会重放。
- 压板持续压住或移开不重播：只在出现 `"vine"` step 时播一次即可满足。

### paper_undo · 撤销

位置：`game.gd` `_undo()` 第 267 行，加在 `if session.undo():` 成功分支内。

`session.undo()` 返回 false（无可撤销动作）时静音。

## 5. 互斥与验收

- 撤销只播撤销声，不播机关声；黄纸离开压板不播关门声。
- 第 8 关常规路线用黄纸压板，不会产生目标声。其他布局若由目标纸压板，可能叠加约 700 ms 的 `ui_goal_match.wav`。
- 验收顺序：第 4 关听碰墙 → 第 7 关听切层和裁剪 → 第 8 关听完整开路 → 连续撤销三次检查是否刺耳。
- 接入后用手机扬声器和耳机分别试听。保留静音时的视觉反馈。

## 6. 重新生成

在仓库根目录运行，只依赖 numpy：

```sh
python game/tools/forest_sfx.py                                    # 写入 game/assets/fold_audio/
python game/tools/forest_sfx.py <输出目录> --sheet <png路径>        # 另出声谱图
```

随机种子固定为 20261213，同一 numpy 版本下重复运行得到逐字节一致的文件。脚本会覆盖同名 WAV。

## 7. 本批未覆盖

- 清单中「试听后补」的 3 条：`paper_lift.wav`、`fold_invalid.wav`、`ui_hint.wav`。
- 界面与教学 7 条、三主题独立 BGM 3 首、后续机关候选 6 条。
- 三主题裁刀 3 条已制作，接入说明见 [theme-cutter-sfx-integration.md](theme-cutter-sfx-integration.md)。
