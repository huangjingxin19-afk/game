# 机关开发与接入

以下路径相对 game。正式目录和测试示例分开，调试时使用内存中的 LevelData 及临时存档路径。

## 一次操作的边界

1. `levels/devices/device_set.gd` 将新资源或旧字段编译为初始状态。失败时 `to_level()` 返回空字典，原因见 `device_error`。关卡结果的 `device_ids` 保存资源 ID 到机关种类的映射。旧关卡不必补填 ID。
2. `board/fold_rules.gd` 的 `resolve_fold` 检查纸张、可折性、边界、格线墙和空洞。手势、求解器和动作重放都经过同一入口。失败保留原状态，以 `reason` 及可用的 `blocked_cell`、`blocked_edge` 反馈碰撞。
3. `resolver.gd` 先处理裁剪垫、传送、同色合并和连接，再转盘、海浪、藤蔓压板，最后剪刀。海浪移动结束时，仍接触甩出式漩涡的相连纸片一起旋转，再沿浪向转过四分之一圈的方向甩出。每折只结算一次浪，追加旋转不再启动海浪。剪刀按最后的位置检查连接。成功时 `landed` 为折叠落地快照，`state` 为最终结果，`steps` 依次包含 fold、可选 turn、wave、浪后 turn、vine 和 scissors。裁剪和传送使用折叠本身的 cuts、transfer_from 和 transfer_to 绘制。
4. `board/session.gd` 拒绝过期预览，每次提交只增一条历史和动作。判胜与存档读取最终状态。撤销直接恢复上一步快照。界面调用一次 `take_steps()` 取出演出，读档不再播放。
5. `presentation/mechanism_player.gd` 持有操作锁，负责收起旧折页及顺序播放。取消时传入棋盘及已提交状态，旧播放返回 false，调用方停止旧结算界面。剪刀只改显示副本。绘制上下层、遮挡和切口由 `mechanism_layers.gd` 协调。

## 关卡资源

| 子资源 | 参数 | 限制 |
| --- | --- | --- |
| PaperCutter | cell | 有效格 |
| PaperPortal | entry、exit、owner | 固定为 -2，跟随青纸为 0，跟随橙纸为 1 |
| PaperScissors | start、direction、trigger_range | 格线顶点、四向单位向量、-1 感应到边缘，0 不主动触发 |
| PaperWall | start、end | 两个格线顶点，每段单独命名，可多段 |
| VinePlate | cell、gates | 独立空格，关联一个或多个 PaperWall 的 ID。任意纸落稳压住后永久开路，下一折生效 |
| PaperWave | cell、direction、grade | 初始空格、四向单位向量、1～3 格最大推距 |
| PaperTurntable | pivot、button、clockwise | 不设按钮为漩涡，设置盘外按钮为纸轮。两者共用单实例限额 |

坐标从零开始。数组顺序不决定触发顺序。墙和压板可多实例，其他机关每类最多一个。不要给使用 devices 的关卡同时填写非默认旧字段。换主题不改变机关的触发方式。天空阵风沿用海浪的结算规则，在正式关卡显示风纹、羽毛和卷风。

浪格或风纹在折前为空、折叠与旋转结算后被覆盖时触发一次。沿箭头从所在连续棋盘的上游边界扫描到墙、缺口或边界。沿线各颜色、各层纸张按连接片去重，直接受力的纸片每格同步移动，侧面被带动的纸只参与剩余步数。墙、空洞、边界、裁剪垫使整片停下，后方接触的纸也停，其他纸继续移动。移动保留原有剪口和纸层，结束后再结算剪刀。风浪与传送门仍不混用。

## 浅海螃蟹剪与云端传送

在关卡的 `devices` 中添加对应资源。外观随章节的 `art` 或关卡的 `theme_override` 选择，无须额外配置皮肤。其他主题沿用原有剪刀、传送图标和反馈时长。

- 海洋的 PaperScissors 使用 presentation/crab_art.gd 绘制边框螃蟹。珊瑚橙虚线从配置的双箭头起点开始，气泡标示可感应的虚线段，启用 new_crossing_only 后比较操作前与所有位移结束后的同色实体连接。只有感应段出现新的跨线连接才启动，剪刀沿该段连续纸面剪至缺口或障碍，红色预览读取本次结算中确有连接的剪切段。螃蟹从上游边框出发，障碍只影响走路或潜行的选择。第 13 关的独立教学示例见 tutorial/guides/crab.tres。
- `sky` 配合 `PaperPortal` 显示云隙星门。固定入口用深色云隙，随纸入口增加金色折角，出口有金星。配置随纸入口时，应把 `entry` 放在归属纸上。翻折和纸轮旋转都会带动入口，出口留在原格。
- `presentation/portal_art.gd` 统一选择贴图并绘制待机、预览和传送。天空保留 0.322 秒翻折，落地后另用 0.46 秒收纸、传递和释放。星光出发时播传送音，出口目标提示跟随到达时刻。其他主题整段传送折叠仍为 0.46 秒。

从仓库根目录运行专项脚本。后两条需要图形窗口，最后一条用临时棋局录制四向剪切、礁石阻挡、固定传送、随纸传送及纸轮联动，帧文件保存在 `.runtime/device-capture/`，不登记新关卡。

~~~sh
godot --headless --path game --script res://tests/sky_portal_check.gd
godot --path game --audio-driver Dummy --resolution 430x820 --script res://tests/scissors_check.gd
godot --path game --audio-driver Dummy --resolution 430x820 --fixed-fps 30 --script res://tests/capture_device_themes.gd
~~~

## 示例：给内存中的关卡配置转盘和剪刀

```gdscript
func check_combo() -> void:
    var level = preload("res://levels/level_data.gd").new()
    level.cyan.assign([Vector2i(1,2), Vector2i(1,3), Vector2i(1,4), Vector2i(2,4)])
    var wheel := PaperTurntable.new()
    wheel.id = &"wheel"
    wheel.pivot = Vector2i(3,2)
    var blade := PaperScissors.new()
    blade.id = &"snip"
    blade.start = Vector2i(0,1)
    level.devices.assign([wheel, blade])
    var data: Dictionary = level.to_level()
    assert(not data.is_empty(), level.device_error)
    var session = preload("res://board/session.gd").new(data)
    var action: Dictionary = session.preview(0, Vector2i(1,4), Vector2i.UP)
    assert(action.valid and action.steps.size() == 3 and action.cut_count == 1)
    var committed: bool = session.commit(action)
    assert(committed and session.history.size() == 1)
```

## 扩展一类机关

- 在 levels/devices 继承 PaperDevice，导出专属参数，实现 kind 和 collect。参考 cutter.gd。为 device_set 的默认值、冲突检查、坐标验证和运行时初始化补充对应逻辑。
- 纯规则接收只读输入，返回新快照或失败原因。纸张身份和实体连接复用 board/paper_links.gd，格线碰撞复用 walls.gd。外部阻挡在结算时采样，动画不访问单局对象。
- 在 resolver 明确插入顺序，给步骤提供 kind、state 和绘制所需数据。表现层在播放器及分层绘制处接入，取消时清除临时状态。只有影响玩法的数据才进入提示键或动作重放。布局变化递增 layout_revision，修改存档语义时保留旧版本读取路径。
- 剪刀每段保留 vertex、bond、colors。stop 表示离纸、墙壁、阻挡或记录截止。v5 中途退出可能是零段或前缀，v6 在开始播放前已写入实际段数。恢复时按第六项精确重放，忽略实时阻挡回调，不补剪。离线提示按实际纸片区分折线，部分切口也参与状态编码。

## 针对性验证

在仓库根目录运行以下命令。首次运行先用 Godot 4.7.2 导入 game。

```sh
godot --headless --path game --script res://tests/mechanism_check.gd
godot --headless --path game --script res://tests/scissors_check.gd
godot --headless --path game --script res://tests/turntable_check.gd
godot --path game --resolution 430x820 --fixed-fps 30 --script res://tests/scissors_check.gd
godot --path game --resolution 430x820 --fixed-fps 30 --script res://tests/turntable_check.gd -- --capture
```

最后两项需要图形环境。剪刀检查对比上下遮挡像素和已经切开的连接，转盘测试通过手势驱动真实棋盘，帧图输出到仓库的 .runtime/turn-live 目录。
