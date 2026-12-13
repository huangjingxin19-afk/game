# 动态选关地图

用 Godot 4.7.2 打开项目，运行主场景，从「选择关卡」进入。地图嵌在选关页内，由主场景传入进度。运行时无需 HTML 或外部插件。

## 数据与交互

- 打开选关时，主场景用 Catalog.map_nodes 生成快照，调用 set_progress(nodes, current_id)。首次解锁时可传入 animate，取消切关时用 preserve 保持滚动位置。
- 地图根据章节 ID 和章内编号定位。自定义章节 ID 会按该章首关的主题 ID 匹配。永久关卡 ID 用于定位当前进度。每个主题对应一个章节，预留十个位置。
- level_selected(index) 只发出已开放真实关卡的目录索引。主场景再次检查解锁，处理续玩、切关确认及保存。back_requested 返回主菜单。浏览占位关不创建 Session，也不写入存档。
- 从第 1 关向上浏览至第 30 关。手指移动超过 5 个地图像素即视为拖动。滚轮和右上角定位按钮均可移动视野。

## 开放新章节

1. 按[关卡说明](../levels/README.md)建立正式资源。例如海洋章使用 ocean 作为章节 ID、themes/ocean.tres 作为 art，第一关使用独立永久 ID ocean_001。
2. 将章节资源加到 levels/catalog.gd 的 CHAPTERS。顺序为 forest、ocean、sky。地图自动用真实数据替换已登记的占位符。未登记的位置继续显示敬请期待。章节进度分母只统计实际登记的关卡。
3. 用新旧存档验证前一章最后一关到下一章第一关的解锁。正式目录增加章节时，同步更新 tests/level_map_check.gd 中森林单章的预期。

## 美术与维护

地图宽度固定为 215 个逻辑像素，按实际窗口等比计算可见高度，Y 向上递减。安全区只约束标题栏和交互位置。地形与远景共用长卷坐标，青纸、箭头与关卡标记在标题栏下方统一裁剪。chapters 下的 points 是按钮中心。terrain.png 为静态地形，纹理顶部对应地图 Y = -1750。改路线时同步调整地形上的路径、节点坐标及相关动画锚点。props.png 每格 106 × 64，两列排列，绘制原点在格内 (53, 38)。动态景物由 ambient 目录的三套脚本绘制，按钮命中框独立。地图隐藏或打开对话框时停止刷新。

## 验证

从仓库根目录执行以下命令。测试使用独立临时存档。

~~~sh
godot --headless --path game --script res://tests/level_map_check.gd
godot --headless --path game --script res://tests/campaign_check.gd
godot --path game --script res://tests/level_map_check.gd -- --capture=绝对截图目录
~~~

前者检查森林十关与两个未开放章节，第二项使用三章共三十关的合成数据。最后一项需要图形窗口。
