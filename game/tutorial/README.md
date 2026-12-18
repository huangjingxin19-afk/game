# 棋盘引导与自动演示

基础教学沿用用户提供的道具引导模块的弹窗和分段演示方式，将内容、播放器和阅读进度分开。前三关由 board_coach.gd 在棋盘内引导。第一关展示手势，第二关停顿五秒后显示下一步，第三关依次点亮两种纸和目标。引导只读取当前局面与提示表，通关后重玩不显示，图鉴保留独立示例。

森林章从第 4 关起依次弹出倒木、缺口、裁剪、切层和压板教学。初次进入对应关卡时展示，未关闭就退出会再次出现。浅海章在第 11、13、14、16、17 关展示，天空章在第 21、22、23、24、27、28、29 关展示。可从地图左下角或关卡顶部打开「折纸图鉴」。

## 增加教学

1. 用 Godot 复制 guides/fold_goal.tres，修改永久 id、标题、图标、说明、initial_prompt。example 使用内嵌的独立示例，避免透露正式关卡解法。
2. 在 example 指定 LevelData。坐标从零开始，先列后行。独立示例不登记到正式章节。为每次折叠配置 paper、start、direction、prompt、result_note 和结果停留秒数 hold。
3. 在 catalog.tres 的 guides 数组加入新资源。在相关正式关卡的 tutorial_ids 数组中按顺序填入对应的教学 ID。多关可引用同一 ID，首次阅读后不再自动弹出。未知 ID 会被跳过。
4. require_win 为真时，末步必须满足真实过关条件。普通机关讲解可关闭该选项。关卡教学保持静音。图鉴由 `atlas/demo.gd` 在演示经过动作时间点时播放实战音效，降低 3 dB。跳转和复位不补播，不播放通关庆祝音。演示依次展示目标、手势、翻折、反馈和复位，不会提交玩家操作。
5. 运行独立预览或测试，核对手势、同色目标和文字。F6 预览进入第一关并使用临时存档。若要预览其他教学，在本地调试场景给对应关卡配置教学 ID。

## 扩展特殊步骤

普通折叠直接复用 TutorialStep。特殊动作可继承 tutorial_step.gd，重写 prepare(before, goals) 和 render(board, clip, time)。前者不改输入，返回包含 after 和 length 的字典，拒绝时返回空字典。后者按片段内时间绘制，须支持跳转、重复和复位。多步默认使用前一步 after，对照示例可设置 reset_example 从原始布局重演。共用时间点定义在 tutorial_step.gd，使用 clip.landing 判断机关启动时间。播放器在正式显示前预检全部步骤。螃蟹剪使用 crab_step，风浪和转盘使用 sky_step。所有教学步骤都应为合法操作。玩家实际遇到的阻挡仍由游戏正常反馈。

## 图鉴

在 atlas/index.gd 的 ITEMS 添加条目，SKINS 注册教学 ID、主题序号和首次遇到的关卡 ID。规则相同的外观共用一个条目，未上线的外观留空关卡 ID。每个外观自动循环一套核心演示，最多两次折叠。CORE 可指定与外观 ID 不同的演示，TOPIC 将组合教学映射到对应条目。首次进关仍按 tutorial_ids 播放完整教学。图标绘制见 atlas/stamp.gd。暂停时按关卡主题选中外观，底部可直达相关条目。

图鉴按玩法计数，章节印章统计该主题已上线的外观。关卡教学固定为 1×，不显示倍速控件。仅图鉴提供 0.5×、1×、1.5×、2× 四档倍速，默认 1×，保存在 settings.cfg 的 tutorial/speed 中。只缩放演示时间轴，前三关的实时引导和游戏操作保持原速。图鉴中点击倍速按钮循环切换，保持当前进度与暂停状态。星标只统计可见外观，兼容旧版演示的查看记录。对局内的快捷入口优先展示当前棋盘、最近一次无效翻折相关的已解锁演示。访问和查看记录保存在存档旁的 .atlas.cfg 文件，兼容旧存档的已完成关卡和当前对局。图鉴的查看记录与自动教学互不影响。

## 已读记录和测试

存档从 v5 起使用可选数组 read_guides 记录已读 ID。点击「下一条」仅记录当前项，点击右上角或返回键记录本次剩余全部，手动重看不写档。旧存档缺少该字段时按未读处理。预览和测试使用临时路径，不清空玩家存档。

~~~sh
godot --path game res://tests/tutorial_lab.tscn
godot --path game --resolution 430x820 --fixed-fps 30 --script res://tests/atlas_check.gd -- --capture
godot --headless --path game --script res://tests/tutorial_check.gd
godot --path game --resolution 430x820 --fixed-fps 24 --script res://tests/tutorial_check.gd -- --capture=D:/test/.runtime/guide-capture
~~~

最后一条会录制第一关交互过程的连续 PNG 帧及后续关卡截图。使用空目录和指定帧率，以便在固定帧核对动画。
