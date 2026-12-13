# 界面与基础操作音效接入说明

对应 [音效制作清单](../../折纸解谜-音效与音乐清单.md) 的「试听后补」3 条和「界面与教学」7 条。素材已放入 `game/assets/fold_audio/`，**尚未接入代码，也未在手机上试听**。

行号按提交 `b68ca1b`。接入前请核对当前代码，文件可能已经变动。

## 1. 交付素材

全部为单声道 48 kHz、16-bit PCM WAV，去头部静音、尾部升余弦淡出、带 TPDF 抖动。

### 棋盘音效家族（文件峰值 −11.5 dBFS，登记 −11 dB）

| 文件 | 音效 | 实测时长 | 峰值 | 频谱重心 | cue 名 |
| --- | --- | ---: | ---: | ---: | --- |
| `paper_lift.wav` | 起折摩擦 | 94 ms | −11.5 dBFS | 4941 Hz | `paper_lift` |
| `fold_invalid.wav` | 无效折叠 | 88 ms | −11.5 dBFS | 506 Hz | `fold_invalid` |

### 界面音效家族（文件峰值 −6.0 dBFS，登记 −10 ~ −14 dB）

| 文件 | 音效 | 实测时长 | 峰值 | 频谱重心 | 登记 | 有效峰值 | cue 名 |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- |
| `ui_hint.wav` | 请求提示 | 135 ms | −6.0 dBFS | 1315 Hz | −13 | −19.0 dBFS | `hint` |
| `ui_restart.wav` | 重来／重开 | 299 ms | −6.0 dBFS | 4559 Hz | −12 | −18.0 dBFS | `restart` |
| `ui_pause_open.wav` | 暂停菜单打开 | 153 ms | −6.0 dBFS | 7055 Hz | −13 | −19.0 dBFS | `pause_open` |
| `ui_pause_close.wav` | 暂停菜单关闭 | 129 ms | −6.0 dBFS | 7635 Hz | −13 | −19.0 dBFS | `pause_close` |
| `ui_dialog_click.wav` | 对话框通用点击 | 64 ms | −6.0 dBFS | 1535 Hz | −14 | −20.0 dBFS | `dialog_click` |
| `ui_save_ok.wav` | 保存成功 | 225 ms | −6.0 dBFS | 3278 Hz | −11 | −17.0 dBFS | `save_ok` |
| `ui_save_fail.wav` | 保存失败 | 280 ms | −6.0 dBFS | 895 Hz | −10 | −16.0 dBFS | `save_fail` |
| `ui_guide_page.wav` | 教学卡片翻页 | 159 ms | −6.0 dBFS | 8020 Hz | −13 | −19.0 dBFS | `guide_page` |

时长全部落在清单区间内。头部静音 ≤0.29 ms，尾端 −90 dB，无削波。300 Hz 以上能量占比：除 `fold_invalid` 为 63% 外，其余都在 95% 以上，手机扬声器能放出来。

[声谱图质检图](ui-sfx-spectrograms.png) 每行一条，上半波形、下半声谱图（对数频率，上方为高频）。

## 2. 为什么分两个家族

现有界面包 `ui_confirm` / `ui_goal_match` / `ui_level_clear` / `ui_all_clear` 是 48 kHz **立体声**、文件峰值 −1.5 ~ −4.8 dBFS、登记 −9 ~ −15 dB，折算后有效峰值 −12.5 ~ −17.8 dBFS；棋盘音效（`paper_settle` 等）文件峰值 −11.5 dBFS、登记 −11 dB，有效峰值 −22.5 dBFS。**界面音效本来就比棋盘音效响一档**。

所以这批按用途分两档：

- `paper_lift`、`fold_invalid` 是棋盘操作，跟 [森林章那 6 条](sfx-integration.md) 完全同档：文件 −11.5 dBFS、登记 −11 dB。
- 8 条 `ui_*` 跟现有界面包同档：文件统一 −6.0 dBFS，登记 −10 ~ −14 dB。清单要求的「单声道 48 kHz、16-bit」照做，声道数与现有界面包不同。

`ui_dialog_click` 登记最轻（−14 dB）因为它最高频；`ui_save_fail` 登记最重（−10 dB）因为它需要被注意到。

## 3. 音高全部落在 C 大调

现有界面音效的主频在 C 大调上：`ui_level_clear` 为 261 / 1045 / 1317 / 1566 / 2096 Hz（C4 / C6 / E6 / G6 / C7），`ui_goal_match` 为 1317 / 1759 / 2641 / 3526 Hz（E6 / A6 / E7 / A7）。这批带音高的音效全部取 C 大调内的音，实测主频与目标一致：

| 音效 | 用音 | 实测主频 | 清单要求 |
| --- | --- | ---: | --- |
| `ui_hint` | G5 木琴单音（音条按 1:4:10 调音） | 785.2 Hz | 柔和的木琴单音，短于目标提示（`ui_goal_match` 700 ms） |
| `ui_save_ok` 尾音 | C7 钟琴泛音 1 : 2.76 : 5.4 | 2093.3 Hz | 一点清亮尾音 |
| `ui_save_fail` | C5 → A4，小三度下行 | 520.0 → 437.5 Hz | 柔和双音下行，避免刺耳 |
| `ui_pause_open` | G5 滑到 A5 | 800 → 875 Hz | 音高微升 |
| `ui_pause_close` | A5 滑回 G5 | 850 → 800 Hz | 音高轻落 |

`fold_invalid` 刻意**不带音高**（只有低中频模态和闷噪声），清单要求「避免警报音」。

## 4. 导入

与上一批不同，**这批的 `.import` 也要由 Godot 生成**。工程已用 Godot 4.7.2 为前 9 条素材生成过导入配置（WAV 压缩模式 2），这 13 个文件放进去后首次打开工程会自动生成，**生成后请与素材一起提交**。不要手写 `.import`。

## 5. 登记到 EFFECTS

`game/presentation/game_audio.gd` 的 `EFFECTS` 字典追加 10 条：

```gdscript
&"paper_lift": [preload("res://assets/fold_audio/paper_lift.wav"), -11.0],
&"fold_invalid": [preload("res://assets/fold_audio/fold_invalid.wav"), -11.0],
&"hint": [preload("res://assets/fold_audio/ui_hint.wav"), -13.0],
&"restart": [preload("res://assets/fold_audio/ui_restart.wav"), -12.0],
&"pause_open": [preload("res://assets/fold_audio/ui_pause_open.wav"), -13.0],
&"pause_close": [preload("res://assets/fold_audio/ui_pause_close.wav"), -13.0],
&"dialog_click": [preload("res://assets/fold_audio/ui_dialog_click.wav"), -14.0],
&"save_ok": [preload("res://assets/fold_audio/ui_save_ok.wav"), -11.0],
&"save_fail": [preload("res://assets/fold_audio/ui_save_fail.wav"), -10.0],
&"guide_page": [preload("res://assets/fold_audio/ui_guide_page.wav"), -13.0],
```

相对电平已经做进文件，登记音量按上表即可，不要再单独补偿。

注意当前 `play_cue()` 对未登记的 cue 会 `push_error` 后直接返回（不会崩），所以漏登记的表现是「没声音 + 控制台报错」。如果想要和 `cutter_streams` 一样的「缺文件也能跑」行为，可以把这 10 条也改成 `_ready()` 里 `ResourceLoader.exists()` 加载；但它们是核心界面反馈，不像主题裁刀那样有回退目标，建议直接 `preload`。

SFX 池已是 8 路（`SFX_POOL_SIZE := 8`），本批不需要扩容。清单要求「同一次操作只播一个界面反馈」，接入时注意下面各条之间的互斥。

## 6. 触发点

### paper_lift · 起折摩擦

位置：`game/scenes/game.gd` `_drag()` 第 531–539 行，`gesture.direction != prior` 分支内。

条件：`candidate.valid` 为真时播放。**每个手势只播一次**——清单要求「同一手势转向或抖动不重复」，所以要加一个布尔标记，在 `gesture.begin()` 成功和 `_cancel()` 里重置。`_drag()` 只在方向变化时重算候选，不加标记的话来回拖动会反复响。

### fold_invalid · 无效折叠

位置：`game.gd` `_touch()` 第 496–509 行的松手分支。

现状：第 499–501 行已经处理了 `reason == "wall"` → `wood_block`。在这之后、`else: _cancel(true)` 之前插一条：

```gdscript
elif accepted and not result.get("valid", false):
    game_audio.play_cue(&"fold_invalid")
    _cancel(true)
```

- `accepted` 为真表示有明确折叠方向，所以轻点、主动取消、拖出棋盘（`accepted` 为假）天然静音，符合清单要求。
- `reason` 为 `"hole"`、`"out_of_bounds"`、`"turn_blocked"`、`"invalid_exit"` 时响；`"wall"` 已经被上一条分支接走，不会重复。
- 第 552–559 行 `_show_gesture()` 已经有对应的文字提示，音效只在松手时补。

### hint · 请求提示

位置：`game.gd` `_request_hint()` 第 426–438 行。

三条路径里只有两条该响：

- 第 429–432 行（`hint_stage == 1` 且有 `paper`，进入第二段提示）→ 响。
- 第 433–434 行（`hint_result` 非空，直接 return）→ **静音**，这是清单说的「无响应时静音」。
- 第 435–438 行（首次算出建议）→ 响。

两段提示共用一条，符合清单。

### restart · 重来／重开

位置：`game.gd` `_restart()` 第 282–290 行，加在 `session.restart()` 之后。

清单写「取消重开不响」。当前 `restart_button` 和结算页的「重玩」都直接调 `_restart()`，**没有确认弹窗**，所以暂时没有取消路径；如果以后加了确认弹窗，只在实际重置棋局后响。`_refresh()` 第 396 行在 `session.history.is_empty()` 时禁用重开按钮，不会出现「空棋局重开」。

### pause_open / pause_close · 暂停菜单开关

- `pause_open`：`game.gd` `_pause()` 第 306–318 行，放在三个早退判断之后、`_show_dialog("pause", ...)` 旁边。
- `pause_close`：`game.gd` `_close_dialog()` 第 383–387 行。

清单的两条限制需要额外处理：

- **「教学返回暂停时不重复」**：从暂停进教学再返回时，暂停面板会再次出现，但不应该再响 `pause_open`。需要确认返回路径是重新调 `_pause()` 还是直接 `_show_dialog("pause", ...)`，只在前者响。
- **「跳转教学或主页时不叠加」**：`pause_close` 只在「继续」「返回」这类真正恢复棋局的按钮上响；「查看教学」「保存并返回主菜单」不该响。当前 `_close_dialog()` 是统一的关闭入口，需要按 `modal` 和触发的动作区分。

清单还建议：暂停菜单点「继续」时改用关闭声并抑制原来的 `confirm`。

### dialog_click · 对话框通用点击

位置：`game.gd` `_show_dialog()` 第 362–381 行，第 371–372 行的按钮创建处。

```gdscript
for action: Array in actions:
    PixelUI.button(overlay_actions, action[0], action[1])
```

清单要求「无专属音效的按钮生效」时响，且「禁用、按下未松开、重复点击静音」。现有 `actions` 的元素是 `[标签, Callable]`，专属音效（`confirm` / `level_clear` / `all_clear` / 上面几条）是在 Callable 里自己播的。所以最简单的做法是给按钮包一层：按下时记标记、抬起且未禁用时播 `dialog_click`，再调原 Callable；已经在 Callable 里播了专属音效的按钮跳过。

`_show_dialog()` 第 377 行 `overlay_actions.get_child(0).grab_focus()` 会让第一个按钮获得焦点，键盘回车也会触发，注意别因此重复响。

### save_ok / save_fail · 保存结果

位置：`game.gd` `_manual_save()` 第 321–330 行，按 `_persist()` 的返回值分支。

- 成功 → `save_ok`；失败 → `save_fail`。
- **「自动保存成功静音」**：`_persist()` 在 `_restart()` 和每次折叠后也会被调用，那些路径不要响，只有 `_manual_save()` 响。
- **「切到主页仍能听完」**：`return_home` 为真时会走 `_show_home()`，它只调 `set_music(false)`（只停音乐，不碰 SFX），所以 `save_ok` 能播完。接入时确认这条路径没有调 `suspend_playback(true)`。
- **「连续失败只提醒一次，成功后重置」**：需要加一个标记，连续失败时只在第一次响。

### guide_page · 教学卡片翻页

位置：`game/tutorial/tutorial_card.gd` 的 `present()` 第 81–90 行，和 `continue_button`（第 63 行创建）绑定的 `on_continue`。

清单要求「点击下一条并切换到另一张卡片」时响，「卡内动画循环、跳过和末页关闭不播」。`present()` 第 86 行把按钮文字分成 `has_next`（「下一条」）、`replay`（「返回暂停」）和默认（「开始折纸」）三种，**只在 `has_next` 为真时响**。

## 7. 验证

在仓库根目录运行。第一条只跑音频，第二条用独立存档和真实棋盘检查事件与音效总线输出。

~~~sh
godot --headless --path game --audio-driver Dummy --script res://tests/check.gd -- --audio-only
godot --path game --resolution 430x820 --audio-driver Dummy --script res://tests/sfx_check.gd
~~~

`game/tests/sfx_check.gd` 目前覆盖前 9 条素材，本批接入后建议把 10 条新 cue 也加进去。

验收顺序：

- 全章反复起折，确认 `paper_lift` 每个手势只响一次、连续拖动不刷屏。
- 第 5 关故意往空洞和界外折，确认 `fold_invalid` 响而撞墙仍是 `wood_block`。
- 连续点提示按钮三次（第一段 → 第二段 → 无响应），确认前两次响、第三次静音。
- 暂停菜单开关各三次；进教学再返回，确认 `pause_open` 不重复。
- 手动保存成功一次、故意写失败两次，确认 `save_fail` 只响一次。
- 多卡教学点「下一条」翻两页，再点末页关闭，确认只有翻页响。

## 8. 重新生成

在仓库根目录运行，只依赖 numpy：

```sh
python game/tools/ui_sfx.py                                    # 写入 game/assets/fold_audio/
python game/tools/ui_sfx.py <输出目录> --sheet <png路径>        # 另出声谱图
```

脚本复用 `game/tools/forest_sfx.py` 的合成工具，自身加了三个界面专用工具：`tone()`（带泛音衰减的单音）、`glide()`（音高滑动的短音）、`sweep_noise()`（时变带通，用 Chamberlin 状态变量滤波器做滑入滑出）。

随机种子固定为 20261215，同一 numpy 版本下重复运行得到逐字节一致的文件。脚本会覆盖同名 WAV。
