# 纸间折影

**决赛冻结版 [1.0.43（44）](https://github.com/huangjingxin19-afk/game/tree/finals-freeze-1.0.43)** · Android arm64-v8a · 提交 `a283b81`。复现决赛版本时请检出该标签。

森林遗迹、浅海浮台、云端秘境三章各十关。沿四个方向滑动折纸，让目标纸刚好覆盖同色虚线框。带有叶片记号的辅助纸可以帮忙开路，无须归位。

## 运行

使用 Godot 4.7.2 标准版导入 [game/project.godot](game/project.godot)，按 F5 运行。电脑上可用鼠标拖动，手机上使用触屏。

轻点重叠格可循环切换纸层。从地图左下角或关卡顶部打开折纸图鉴，可切换已收录的主题外观并回看演示。

## 动态选关地图

启动后直接进入地图主页。上下拖动或滚动鼠标滚轮浏览三章，右下角定位回到当前关卡。底部按钮外观跟随地图，文字和目的地跟随真实进度。左上角设置可切换环境动效或重播开场，右上角喇叭控制全局声音。完成第 10 关后解锁浅海浮台，完成第 20 关后解锁云端秘境。地图使用游戏原有存档。

[地图模块和章节接入说明](game/level_map/README.md)

## 云端秘境

第 21～30 关从固定星门开始，逐渐学会移动入口、借风停靠和操作纸轮。云朵压板被压下或弹起时，盘内完整的纸片都会旋转。纸轮也能把星门带到另一张纸够得着的位置。详见[天空章节](game/levels/README.md#云端秘境)。

## 浅海浮台

第 11～20 关依次引入漩涡、螃蟹剪和海浪。浪格上的箭头标方向，右下角数字表示最大推距。折入浪格时可预览整条水道和各片落点。沿途所有纸片都会受力，遇墙或边缘提前停下。第 20 关一次折叠可连续触发旋转、推移和剪切。详见[海洋章节](game/levels/README.md#浅海浮台)。

## 森林遗迹

| 第 5 关 · 缺失的木桥 | 第 8 关 · 沉睡的藤蔓 | 第 10 关 · 森林之心 |
|:---:|:---:|:---:|
| ![沿木桥折纸](design-assets/forest/forest_005.png) | ![黄纸压下石板，倒木沉下](design-assets/forest/forest_008.gif) | ![四张纸协作](design-assets/forest/forest_010.png) |

[全部关卡截图、动图与求解报告](design-assets/forest/README.md) · [移动端操作](折纸解谜-移动端交互设计.md) · [教学演示](game/tutorial/README.md)

## 独立试验台

在 Godot 中打开对应场景，按 F6 运行。试验台不占用正式关卡。

- [格线墙](game/tests/wall_lab.tscn) · [碰墙反馈与配置](design-assets/walls.md)
- [潮涌与阵风](game/tests/blower_lab.tscn) · [海洋与天空演示](design-assets/blower.md)
- [剪刀](game/tests/scissors_lab.tscn) · [连续剪切演示](design-assets/scissors-continuous.gif)
- [教学卡片](game/tests/tutorial_lab.tscn)

## 开发与验证

在项目根目录按功能选择测试

```sh
godot --headless --path game --script res://tests/forest_check.gd
godot --headless --path game --script res://tests/blower_check.gd
godot --headless --path game --script res://tests/wall_check.gd
```

[关卡配置、主题资源与存档迁移](game/levels/README.md) · [机关结构、开发规范与接入示例](game/board/mechanisms/README.md)

一次折叠由 `board/fold_rules.gd` 检查合法性，由 `board/mechanisms/resolver.gd` 计算全部结果。单局只提交一次。画面按 `presentation/mechanism_player.gd` 顺序播放，各层绘制由 `presentation/mechanism_layers.gd` 调度。可编辑的机关资源位于 `levels/devices/`。路径均相对 `game/`。

[项目资料索引](项目首页.md) · [主题配置](game/themes/README.md) · [音效来源](折纸解谜-音效与音乐清单.md)

## 历史版本

[旧五关与初版吹风机](https://github.com/huangjingxin19-afk/game/tree/archive/original-five)保留了改版前的 Godot 工程、提示数据和早期设计稿。APK、签名和本地录制缓存不随仓库分发。
