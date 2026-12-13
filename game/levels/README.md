# 关卡与章节配置

正式关卡顺序由 catalog.gd 的 CHAPTERS 和各章资源内的 levels 数组决定。现有五关保留在 original 章节，不预设海陆空的先后顺序。关卡编号随顺序生成，永久 ID 不随编号、标题或目录改变。

## 增加一关

1. 在 Godot 文件系统中复制 original/level_003.tres，设置全局唯一的 id（如 level_006）。同一关的后续修改沿用 ID，调整棋盘、初始位置、目标或机关规则时递增 layout_revision。
2. 在检查器中填写 board_size、cyan、orange、cyan_goal、orange_goal、holes 和机关位置。坐标统一为从零开始的 (列, 行)，左上格为 (0, 0)，未放置的机关为 (-1, -1)。holes 留空表示完整矩形。空洞不能放纸、目标或机关，折叠不能落入或跨过空洞。墙使用 wall_segments，坐标表示格线顶点。[格线墙说明](../../design-assets/walls.md)包含示例和限制。
3. 将关卡资源拖入章节的 levels 数组。新建章节时复制 original/chapter.tres，修改 id、title、levels 和 art，在 CHAPTERS 中按顺序登记。复制 themes/default.tres 后可以单独调整背景贴图、棋盘框、双色格和音乐。异形棋盘沿有效格描边。前三关使用正式主题资源 forest、ocean、sky。关卡的 theme_override 优先于章节 art，从第三关复制后需清空该项才能继承章节主题。
4. 填写最少步数与文字提示。默认使用离线求解器。剪刀关自动跳过动态提示，复杂关也可手动关闭 bake_hints。剪刀位置是格线顶点，trigger_range 为 -1 时感应至外接矩形边缘，空洞会阻断检测。
5. 从仓库根目录执行下面的命令。单关生成时只传该关永久 ID，生成全部时省略末尾的双横线及其后参数。关卡规则改变后要同步更新提示数据。

~~~sh
godot --headless --path game --script res://tests/generate_hints.gd -- level_003
godot --headless --path game --script res://tests/check.gd
godot --headless --path game --script res://tests/campaign_check.gd
~~~

## 机关资源

新关卡优先在 `devices` 数组中新建 PaperDevice 的具体子资源，填写关内唯一的 ID。多个墙段分别使用 PaperWall。旧关卡的独立字段仍可使用，使用数组时必须将所有旧字段恢复默认值。详细参数及示例见[机关开发说明](../board/mechanisms/README.md)。

## 海洋漩涡与天空纸轮

每关可配置一台转盘。turn_pivot 填中心格的零起点坐标，默认为 (-1, -1)，即关闭。turn_clockwise 默认开启，关闭则每次逆时针旋转 90°。中心周围 3×3 格必须有效，内部不能布置格线墙。修改布局后递增 layout_revision 并重建该关提示。

机关由按钮配置决定，与关卡美术独立。表中主题为推荐搭配。新资源使用 pivot、button、clockwise 对应下列旧字段。

| 建议主题 | turn_button | 触发条件 |
| --- | --- | --- |
| ocean | 保持 (-1, -1) | 折叠的独立纸片从完全在水域外变为至少一格进入，整片随漩涡转动。吸入和甩出只影响画面 |
| sky | 填写 3×3 区域外的有效格 | 按钮从空到有纸、从有纸到空各转一次。换层或继续压住不重复触发。区域内完整纸片同时旋转 |

折叠落点先结算裁剪和传送，再检查转盘，最后从旋转后的占格感应剪刀。转盘不额外计步。目标、固定装置和压板留在原格，随纸入口跟着纸转。转动不会再次触发传送或裁剪。异色可以叠放，旋转落点上的移动层位于上方。旋转越界、格心轨迹遇墙或空洞、落在裁剪垫或同色静止纸上、天空纸片跨越盘边时，该次折叠无效。旋转使用格心圆弧采样和落点连接边判定。

正式关卡未配置转盘。专项脚本通过内存中的测试纸形驱动游戏，使用隔离存档。第二条命令在 .runtime/turn-live 下生成实机帧。

~~~sh
godot --headless --path game --script res://tests/turntable_check.gd
godot --path game --audio-driver Dummy --fixed-fps 30 --resolution 430x820 --script res://tests/turntable_check.gd -- --capture
~~~

## 存档与地图

- v6 延用 v5 的 current_level_id、layout_revision、completed_levels、paper、moves 和教学已读记录。剪刀关每步第六项是本步实际剪切段数。v5 可能只完成部分演出，v6 在动画前已写入最终段数。两者只重放记录的段数，包括零段，旧档另存后也不补剪。v1 至 v4 的下标按原五关对应表转换。布局变化只重置当前局的动作，保留完成记录。新增前置关后，若原来未完成的当前关被锁定，继续游戏会切到第一道未完成的关卡。
- 地图调用 Catalog.map_nodes(levels, completed_ids, current_id) 获取有序节点。每个节点提供永久 ID、全局下标、章节 ID、章节内序号、主题 ID、标题、难度和完成、解锁、当前状态。玩家可重玩已完成的关和进入第一道未完成的关。地图布点和路线绘制留给后续页面。
- tests/check.gd 验证当前五关的固定路线和备选解法。tests/campaign_check.gd 先检查正式资源，再在内存构建三章共 30 个一步关，演练章节切换、进度与棋盘形状。调试关卡不会写入正式目录或使用玩家存档。带窗口运行并追加 -- --capture=绝对目录 可在 430×820 下保存截图。
