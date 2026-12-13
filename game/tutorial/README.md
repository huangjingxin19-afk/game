# 自动演示教学

基础教学沿用用户提供的道具引导模块的弹窗和分段演示方式，将内容、播放器和阅读进度分开。森林章有七项教学，依次在第 1、3、4、5、6、7、8 关演示折纸、双色目标、倒木、缺口、裁剪、切层和压板。初次进入对应关卡时展示，未关闭就退出会再次出现。在暂停菜单选择「查看教学」可从头重播，关闭后回到暂停。

## 增加教学

1. 用 Godot 复制 guides/fold_goal.tres，修改永久 id、标题、图标、说明、initial_prompt。example 可以引用正式关卡资源，也可以使用独立示例。编辑前核对资源是否共享。
2. 在 example 指定 LevelData。坐标从零开始，先列后行。独立示例不登记到正式章节。为每次折叠配置 paper、start、direction、prompt、result_note 和结果停留秒数 hold。
3. 在 catalog.tres 的 guides 数组加入新资源。在相关正式关卡的 tutorial_ids 数组中按顺序填入对应的教学 ID。多关可引用同一 ID，首次阅读后不再自动弹出。未知 ID 会被跳过。
4. require_win 为真时，末步必须满足真实过关条件。普通机关讲解可关闭该选项。教学播放无循环音效。演示依次展示目标、手势、翻折、反馈和复位，不会提交玩家操作。
5. 运行独立预览或测试，核对手势、同色目标和文字。F6 预览进入第一关并使用临时存档。若要预览其他教学，在本地调试场景给对应关卡配置教学 ID。

## 扩展特殊步骤

普通折叠直接复用 TutorialStep。特殊动作可继承 tutorial_step.gd，重写 prepare(before, goals) 和 render(board, clip, time)。前者不改输入，返回包含 after 和 length 的字典，拒绝时返回空字典。后者按片段内时间绘制，须支持跳转、重复和复位。多步使用前一步 after，播放器在正式显示前预检全部步骤。剪刀结算、碰墙回弹、海浪等尚需专用步骤。

## 已读记录和测试

存档从 v5 起使用可选数组 read_guides 记录已读 ID。点击「下一条」仅记录当前项，点击右上角或返回键记录本次剩余全部，手动重看不写档。旧存档缺少该字段时按未读处理。预览和测试使用临时路径，不清空玩家存档。

~~~sh
godot --path game res://tests/tutorial_lab.tscn
godot --headless --path game --script res://tests/tutorial_check.gd
godot --path game --resolution 430x820 --fixed-fps 24 --script res://tests/tutorial_check.gd -- --capture=D:/test/.runtime/guide-capture
~~~

最后一条会录制连续 PNG 帧和暂停菜单截图。使用空目录和指定帧率，以便在固定帧核对动画。
