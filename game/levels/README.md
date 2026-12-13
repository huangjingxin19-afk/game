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

## 存档与地图

- v5 存档用 current_level_id、layout_revision、completed_levels、paper 和 moves 保存单局及进度。v1 至 v4 的下标按原五关对应表转换。布局变化只重置当前局的动作，保留完成记录。新增前置关后，若原来未完成的当前关被锁定，继续游戏会切到第一道未完成的关卡。
- 地图调用 Catalog.map_nodes(levels, completed_ids, current_id) 获取有序节点。每个节点提供永久 ID、全局下标、章节 ID、章节内序号、主题 ID、标题、难度和完成、解锁、当前状态。玩家可重玩已完成的关和进入第一道未完成的关。地图布点和路线绘制留给后续页面。
- tests/check.gd 验证当前五关的固定路线和备选解法。tests/campaign_check.gd 先检查正式资源，再在内存构建三章共 30 个一步关，演练章节切换、进度与棋盘形状。调试关卡不会写入正式目录或使用玩家存档。带窗口运行并追加 -- --capture=绝对目录 可在 430×820 下保存截图。
