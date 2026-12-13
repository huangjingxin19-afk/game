# 三主题裁刀音效接入说明

对应 [音效制作清单](../../折纸解谜-音效与音乐清单.md) 的「三主题裁刀」3 条。素材已放入 `game/assets/fold_audio/`，**尚未接入代码，也未在真机试听**。

行号按提交 `f2ff485`。接入前请核对当前代码，文件可能已经变动。

## 1. 交付素材

全部为单声道 48 kHz、16-bit PCM WAV，去头部静音、尾部升余弦淡出、带 TPDF 抖动。

| 文件 | 音效 | 主题 | 实测时长 | 峰值 | 频谱重心 | 建议 cue 名 |
| --- | --- | --- | ---: | ---: | ---: | --- |
| `cut_forest.wav` | 咔嚓夹 | 森林 / 默认 | 150 ms | −10.0 dBFS | 4113 Hz | `cut_forest` |
| `cut_ocean.wav` | 吞纸贝 | 浅海 | 185 ms | −11.5 dBFS | 1798 Hz | `cut_ocean` |
| `cut_sky.wav` | 碎纸雷云 | 天空 | 170 ms | −10.0 dBFS | 5548 Hz | `cut_sky` |

时长全部落在清单区间内（100–160 / 140–220 / 130–210 ms）。头部静音 ≤0.12 ms，尾端 −90 dB，无削波。

[声谱图质检图](theme-cutter-spectrograms.png) 每行一条，上半波形、下半声谱图（对数频率，上方为高频）。

### 三条各自立住什么

现有 `paper_cut.wav` 是纯亮噪声：重心 6757 Hz，94.7% 能量在 3 kHz 以上，8 kHz 以上占 50.6%。三条变体要在同一个「纸」的家族里各自可辨：

| 音效 | 重心 | 8 kHz 以上 | 特征 |
| --- | ---: | ---: | --- |
| `paper_cut.wav`（现有） | 6757 Hz | 50.6% | 纯亮噪声，无主题特征 |
| `cut_forest.wav` | 4113 Hz | 1.9% | 木夹咬合的暖中频模态（63% 在 300–1000 Hz）叠纸纤维撕裂 |
| `cut_ocean.wav` | 1798 Hz | 0.0% | 圆润贝壳轻碰（软起音）+ 70 ms 处一颗上滑水泡，3 kHz 以上仅 1.3% |
| `cut_sky.wav` | 5548 Hz | 9.5% | 极短脉冲串的电流噼啪 + 三下递减的纸片脆裂，300 Hz 以下仅 1.4% |

- 清单要求「以现有裁切声作对照，突出夹子的咬合感」→ 森林那条把能量从高频挪到木夹的中频，咬合瞬态在 16.7 ms。
- 清单要求「控制高频和低频，不使用长雷鸣」→ 天空那条 8 kHz 以上只有现有裁切声的不到五分之一，300 Hz 以下 1.4%，闷击模态压在 310/470 Hz 且 12 ms 内衰减完。
- 清单要求「圆润、短尾、避免与海浪推进混淆」→ 海洋那条不铺任何持续噪声，水泡 72 ms 后收尾。

## 2. 导入

**本次没有提交 `.import` 文件**：制作机没有安装 Godot，无法生成。首次用 Godot 4.7.2 打开工程时会自动为这 3 个 WAV 生成 `.import`（含 uid 和内容哈希），**生成后请与 WAV 一起提交**，与现有素材保持一致。不要手写 `.import`。

现有素材的 `.import` 使用 `compress/mode=2`，导入后确认新文件一致。

## 3. 登记到 EFFECTS

`game/presentation/game_audio.gd` 第 9–17 行的 `EFFECTS` 字典追加 3 条：

```gdscript
&"cut_forest": [preload("res://assets/fold_audio/cut_forest.wav"), -11.0],
&"cut_ocean": [preload("res://assets/fold_audio/cut_ocean.wav"), -11.0],
&"cut_sky": [preload("res://assets/fold_audio/cut_sky.wav"), -11.0],
```

音量统一 −11 dB，与现有棋盘音效一致。**相对电平已经做进文件**：森林和天空的峰值比海洋高 1.5 dB，因为咬合与火花都是很短的瞬态，不补一点整体会显得比现有裁切声弱（实测前 50 ms RMS：现有 `paper_cut` −23.3 dB，三条新素材 −25.7 / −24.0 / −25.8 dB）。不要再单独补偿。

SFX 池已是 8 路（`SFX_POOL_SIZE := 8`），本批不需要扩容。

## 4. 触发点

### 现状：三种画面共用一条通用裁剪声

`game/presentation/board_feedback.gd` 第 12 行：

```gdscript
if previous < landing and current >= landing:
    audio.play_cue(&"settle" if fold.cuts.is_empty() else &"cut")
```

只要这一步有裁切就播 `cut`，不看主题。`board_feedback.gd` 第 55–57 行的 `_cut()` 已经会按主题走 `ThemeCutter.draw()`，**音效没跟上**。

### 建议接法：按主题选一条，缺文件时回退

在 `play_feedback()` 里把固定的 `&"cut"` 换成按主题查表。主题 id 取自 `board.stage_art.id`，取值范围是 `default` / `forest` / `ocean` / `sky`（`board_view.gd` 第 528–529 行 `themed_cutter()`，`theme_cutter.gd` 第 145 行把 `default` 映射成 `forest`）：

```gdscript
const CUT_CUES := {
	"default": &"cut_forest", "forest": &"cut_forest",
	"ocean": &"cut_ocean", "sky": &"cut_sky",
}

if previous < landing and current >= landing:
    if fold.cuts.is_empty():
        audio.play_cue(&"settle")
    else:
        var id: String = str(board.stage_art.id) if board.stage_art != null else ""
        audio.play_cue(CUT_CUES.get(id, &"cut"))
```

`play_feedback()` 目前拿不到 `board`，需要把 `board.stage_art` 一并传进来（或传主题 id 字符串）。`EFFECTS` 里没有登记的 cue 会让 `play_cue()` 在 `settings[0]` 处报错，所以 `get()` 的默认值必须指向一个**一定存在**的 cue——现有 `cut` 正好承担这个回退角色，清单也要求「缺少专属文件时回退到现有裁剪声」。

### 音画对齐：现有触发点比画面早约 100 ms

这是本批唯一需要取舍的地方，**先看再决定**：

| 相对落定 | 画面（`theme_cutter.gd`） |
| ---: | --- |
| 0 ms | 反馈阶段开始，`closing` 从 0 起算，夹口张开 |
| 约 58 ms | 帧号 0 → 1，夹口半合 |
| **约 102 ms** | **帧号到 2，夹口完全合拢 / 贝壳闭合 / 闪电击中纸角** |
| 约 109 ms | 碎屑开始飞散（第 159 行 `t = (phase-0.32)/0.68`） |
| 约 143 ms | 纸完全被吞掉（第 154 行 `phase < 0.42` 结束） |
| 约 253 ms | 帧号 2 → 1，开始张开 |

帧号由第 148、151 行决定：`closing = smoothstep(0.05,0.42,phase) * (1 - smoothstep(0.62,1.0,phase))`，`frame = roundi(closing * 2)`；`closing ≥ 0.75` 时帧号为 2，对应 `phase ≈ 0.30`。主题裁刀整段反馈固定 0.34 秒（`board_view.gd` 第 624–627 行 `animation_duration = travel + 0.34`），所以 0.30 × 0.34 ≈ 102 ms。

现有触发点 `previous < landing and current >= landing` 落在反馈阶段**起点**，也就是比咬合画面早约 100 ms。两种处理：

- **省事**：沿用现有触发点。声音先到、夹口后合，纸落定的瞬间就有反馈，但咬合的那一下没有声音对上。
- **对齐**：把触发点从 `landing` 挪到反馈进度 0.30。`play_feedback()` 收到的 `previous` / `current` 是动画时间而非进度，进度要按 `board_view.gd` 第 644 行 `inverse_lerp(animation_landing, 1.0, animation_time)` 换算，触发条件写成 `previous < bite and current >= bite`，其中 `bite = lerpf(landing, 1.0, 0.30)`。**注意第 10 行的落纸声也挂在同一个 `landing` 阈值上**，把裁剪声挪走时不要连带把落纸声一起挪。

建议先按省事版接上试听；如果咬合画面明显「等声音」，再改成对齐版。素材本身不含前导段，咬合瞬态就在文件开头（森林 16.7 ms、天空 0.4 ms、海洋 2.4 ms），对齐版不需要另外裁素材。

## 5. 播放限制

- 每次折叠最多触发一次，`fold.cuts` 里有多格也只响一次——现有代码本来就是一次，不要按 `fold.cuts` 的格数循环。
- 格线剪刀（`scissors` step）是独立演出，不走这条触发链，清单里对应 `scissors_snip.wav`，属后续候选。
- 森林章未使用传送，`portal.wav` 与本批无关。
- 教学循环、读档恢复和取消演出不经过 `play_feedback()`，天然不会重放。

## 6. 验收

- 森林第 7 关听裁剪：木夹咬合是否清楚，与现有通用裁剪声能否区分。
- 浅海与天空关各听一次裁剪：贝壳是否够圆润、水泡是否可辨；雷云是否只有电火花与脆裂、没有拖尾的雷鸣。
- 三条之间来回切关，确认响度一致、不会一条明显偏弱。
- 连续裁剪三步，检查是否刺耳（尤其天空那条的脉冲串）。
- 接入后用手机扬声器和耳机分别试听。

## 7. 重新生成

在仓库根目录运行，只依赖 numpy：

```sh
python game/tools/theme_cutter_sfx.py                                    # 写入 game/assets/fold_audio/
python game/tools/theme_cutter_sfx.py <输出目录> --sheet <png路径>        # 另出声谱图
```

脚本复用 `game/tools/forest_sfx.py` 的合成工具（带通噪声、模态合成、颗粒调制、包络、归一化与抖动），自身只加了两个主题专用工具：`bubble()`（音高上滑的衰减正弦）和 `spark()`（随机位置的极短脉冲串）。

随机种子固定为 20261214，同一 numpy 版本下重复运行得到逐字节一致的文件。脚本会覆盖同名 WAV。
