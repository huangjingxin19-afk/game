# 关卡与章节配置

正式关卡顺序由 catalog.gd 的 CHAPTERS 和各章资源内的 levels 数组决定。正式目录登记 forest、ocean、sky 三章，共 30 关。旧五关和提示已[归档至 GitHub](https://github.com/huangjingxin19-afk/game/tree/archive/original-five)，不再放入本地关卡或测试目录。关卡编号随顺序生成，永久 ID 不随编号、标题或目录改变。

## 增加一关

1. 在 Godot 文件系统中复制 forest/forest_003.tres，设置全局唯一的 id（如 ocean_001）。同一关的后续修改沿用 ID，调整棋盘、初始位置、目标或机关规则时递增 layout_revision。
2. 在检查器中填写 board_size、sheets、holes、devices。坐标统一为从零开始的 (列, 行)，左上格为 (0, 0)，未放置的机关为 (-1, -1)。holes 留空表示完整矩形。空洞不能放纸、目标或机关，折叠不能落入或跨过空洞。墙使用 PaperWall，坐标表示格线顶点。[格线墙说明](../../design-assets/walls.md)包含示例和限制。
3. 将关卡资源拖入章节的 levels 数组。新建章节时复制 forest/chapter.tres，修改 id、title、levels 和 art，在 CHAPTERS 中按顺序登记。复制 themes/default.tres 后可以单独调整背景贴图、棋盘框、双色格和音乐。异形棋盘沿有效格描边。章节资源先挂载 script，再填写 art。关卡的 theme_override 留空时继承章节主题。
4. 填写最少步数与文字提示。默认使用离线求解器。剪刀关按真实连接区分同色纸片。关闭 bake_hints 或提示表缺失、过期时使用关卡文字提示。剪刀位置是格线顶点，trigger_range 为 -1 时感应至外接矩形边缘，空洞会阻断检测。
5. 从仓库根目录执行下面的命令。单关生成时只传该关永久 ID，生成全部时省略末尾的双横线及其后参数。关卡规则改变后要同步更新提示数据。

~~~sh
godot --headless --path game --script res://tests/generate_hints.gd -- forest_003
godot --headless --path game --script res://tests/forest_check.gd
godot --headless --path game --script res://tests/campaign_check.gd
~~~

## 机关资源

新关卡优先在 `devices` 数组中新建 PaperDevice 的具体子资源，填写关内唯一的 ID。多个墙段分别使用 PaperWall。旧关卡的独立字段仍可使用，使用数组时必须将所有旧字段恢复默认值。详细参数及示例见[机关开发说明](../board/mechanisms/README.md)。

## 森林纸张与机关

- 在 sheets 数组中加入 1 至 4 个 ForestSheet。id 在关内唯一，color 使用青 0、橙 1、紫 2、黄 3，每个颜色限一张。数组中靠后的纸位于上层。运行时动作按颜色编号记录，改变颜色、初始叠放次序或目标需增加 layout_revision。
- cells 填不重复的初始格。required 开启时，target 填全部目标格，必须恰好覆盖。辅助纸关闭 required 并留空 target。至少保留一张目标纸。旧版青橙字段仍支持，不能与 sheets 混填。
- 参见 [沉睡的藤蔓](forest/forest_008.tres)。在 devices 中加入 PaperWall 和 VinePlate，把墙的 id 加入压板 gates。压板放在初始空格。任意纸压住后关联倒木永久沉下，撤销和重新开始会还原。允许多压板、每板多段墙。固定倒木无需关联。
- 新关卡统一使用 forest_001 至 forest_010。旧关卡进度不会解锁新章，原有教学已读标记仍保留。撤销恢复折叠前的墙段与压板，读档按动作重放。状态键同时记录纸张颜色集合、连接、墙段和已激活压板。
- 游戏内从暂停菜单回看本关教学。教学目录在 tutorial/catalog.tres，演示使用独立快照，修改棋盘后需复查演示起点、方向和说明。

## 海洋漩涡与天空纸轮

每关可配置一台转盘。turn_pivot 填中心格的零起点坐标，默认为 (-1, -1)，即关闭。turn_clockwise 默认开启，关闭则每次逆时针旋转 90°。中心周围 3×3 格必须有效，内部不能布置格线墙。修改布局后递增 layout_revision 并重建该关提示。

机关由按钮配置决定，与关卡美术独立。表中主题为推荐搭配。新资源使用 pivot、button、clockwise 对应下列旧字段。

| 建议主题 | turn_button | 触发条件 |
| --- | --- | --- |
| ocean | 保持 (-1, -1) | 折叠的独立纸片从完全在水域外变为至少一格进入，整片随漩涡转动。吸入和甩出只影响画面 |
| sky | 填写 3×3 区域外的有效格 | 按钮从空到有纸、从有纸到空各转一次。换层或继续压住不重复触发。区域内完整纸片同时旋转 |

折叠落点先结算裁剪和传送，再检查转盘、海浪和压板，最后从稳定后的占格感应剪刀。转盘不额外计步。目标、固定装置和压板留在原格，随纸入口跟着纸转。转动不会再次触发传送或裁剪。异色可以叠放，旋转落点上的移动层位于上方。旋转越界、格心轨迹遇墙或空洞、落在裁剪垫或同色静止纸上、天空纸片跨越盘边时，该次折叠无效。旋转使用格心圆弧采样和落点连接边判定。

浅海第 11、12、15、20 关配置了漩涡。专项脚本通过内存中的测试纸形驱动游戏，使用隔离存档。第二条命令在 .runtime/turn-live 下生成实机帧。

~~~sh
godot --headless --path game --script res://tests/turntable_check.gd
godot --path game --audio-driver Dummy --fixed-fps 30 --resolution 430x820 --script res://tests/turntable_check.gd -- --capture
~~~

## 浅海浮台

第 13 关首次进入播放螃蟹剪教学，可从暂停菜单回看。橙色双箭头和菱形之间的虚线标记感应范围，前段气泡只表示螃蟹的接近路线，拖动时红色实线仅标出本次将剪断的连接。螃蟹从边框到第一段切口之间遇纸会潜行。

[章节目录](ocean/chapter.tres)使用 ocean_001 至 ocean_010，地图序号 11～20。intro 是打开未通关关卡时显示的简短说明，不占步骤。全部关卡支持两段式提示，第一次标出纸格，再点显示方向。

| 关卡 | 机制 | 最少折数 |
| --- | --- | --- |
| 11 初见回流、12 两岸来信 | 先收纸角再旋转、青纸退出后重新入水 | 2、4 |
| 13 分帆、14 防波堤、15 回旋剪 | 分开收帆、礁石护住橙纸并分次剪开青纸、转后剪 | 3、5、3 |
| 16 浪花邮差、17 靠岸 | 收起船帆再乘浪、三格浪遇礁石停在第二格 | 3、4 |
| 18 涨潮裁帆、19 分道扬帆 | 先推后剪、分片后三纸同乘海浪 | 4、5 |
| 20 灯塔归航 | 旋转后两纸同乘海浪，再靠岸剪开 | 6 |

第 11～14 关使用布局版本 2，第 16～20 关使用版本 3，保留旧通关记录和已读教学，旧布局的未完成操作不会重放。第 15 关保持原布局。

用 godot --headless --path game --script res://tests/ocean_check.gd 验证十关参考解、存档重放、撤销和终关机关顺序。

## 云端秘境

[天空目录](sky/chapter.tres)按 sky_001 至 sky_010 排列。旧进度完成浅海后，地图续玩指向第 21 关。带叶片的辅助纸不计入目标，第 30 关黄纸有目标，紫纸为辅助纸。

| 关卡 | 关键操作 | 最少折数 |
| --- | --- | --- |
| 21 云端来信、22 隔空折叠 | 固定入口只传送落入的一格，两岛仍可一起折 | 2、2 |
| 23 会移动的门 | 橙纸带入口，青纸穿门 | 3 |
| 24 第一缕风、25 借崖停靠、26 雷云之后 | 二档风、两纸分别停靠、裁去伸入风道的纸角 | 3、3、5 |
| 27 风车初转、28 再转一次 | 压下旋转，松开再转 | 2、4 |
| 29 星门轨迹、30 天空之心 | 纸轮带动入口，橙纸穿门，紫纸松开 | 5、6 |

天空使用 PaperWave 的方向与档位，按主题播放阵风。不可与星门同关。纸轮 3×3 范围必须完整，按钮在范围外。第 21、22、23、24、27、28、29 关首次展示教学，演示使用独立小棋盘。每次修改后重建对应提示表，再运行专项检查。

~~~sh
godot --headless --path game --fixed-fps 30 --script res://tests/sky_check.gd
godot --path game --resolution 430x820 --fixed-fps 30 --script res://tests/sky_check.gd -- --capture
~~~

第二条命令将地图、十关棋盘、教学、机关运动和终章画面写入本地 deliverables/sky。测试使用独立存档。

## 存档与地图

- v6 延用 v5 的 current_level_id、layout_revision、completed_levels、paper、moves 和教学已读记录。剪刀关每步第六项是本步实际剪切段数。v5 可能只完成部分演出，v6 在动画前已写入最终段数。两者只重放记录的段数，包括零段，旧档另存后也不补剪。v1 至 v4 的下标按原五关对应表转换。布局变化只重置当前局的动作，保留完成记录。新增前置关后，若原来未完成的当前关被锁定，继续游戏会切到第一道未完成的关卡。
- 地图调用 Catalog.map_nodes(levels, completed_ids, current_id) 获取有序节点。每个节点提供永久 ID、全局下标、章节 ID、章节内序号、主题 ID、标题、难度和完成、解锁、当前状态。玩家可重玩已完成的关和进入第一道未完成的关。地图布点和路线绘制留给后续页面。
- tests/forest_check.gd 验证森林十关和机关对照。tests/check.gd 验证三章三十关的操作、动画与存档恢复。tests/campaign_check.gd 先检查正式资源，再在内存构建三章共 30 个一步关，演练章节切换、进度与棋盘形状。调试关卡不会写入正式目录或使用玩家存档。带窗口运行并追加 -- --capture=绝对目录 可在 430×820 下保存截图。
