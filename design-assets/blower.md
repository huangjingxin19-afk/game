# 潮涌、阵风与原版吹风机

![正式棋盘渲染。预告亮起、取消、再次预告、确认播放](blower-themes.gif)

## 试验台

在 Godot 4.7.2 打开 [blower_lab.tscn](../game/tests/blower_lab.tscn)，按 F6。左上切换海洋、天空和原版机身。方向、档位、纸形、间隔及播放速度都可切换。手动点「吹风」开始，可暂停、逐帧或重置。每帧为 1/24 秒。风浪间隔从棋盘外沿计，原版从占一格的机身前方计。空间不足的间隔会禁用。

- 海洋从海面涌入单道浪，触纸时白沫向两侧散开。天空用错开的卷风和羽毛。三档动画的速度、宽度和抬纸幅度不同。
- 「预告」点亮受力纸边，「取消预告」恢复待机。水滴与羽毛表示来向。预告不显示推力数字、落点或档位箭头。
- 原版机身独有 40、52、60 像素选项。[旧版四向实录](blower-preview.gif)依次演示向右二档、向上一档、向左三档和向下二档。最后一组用断开共享边的同色纸片演示独立运动。

## 棋盘接口

两套效果通过 [BoardView](../game/presentation/board_view.gd) 调用，渲染脚本在 [presentation/blower](../game/presentation/blower/)。进入 ocean 或 sky 主题，棋盘已有纸后，可使用以下接口。示例中的 hit 为受力的纸格，坐标从零开始。

~~~gdscript
if board.prepare_push(hit, Vector2i.DOWN, 2):
    board.push.armed = true
    # 若取消，只需令 armed 为 false。确认后由调用方启动。
    board.push.start()
~~~

- 传入方向、档位 1–3，第四个可选参数选纸，默认顶层。调用方提供迎风侧的格子。相同颜色默认按原纸身份处理，剪开后用连接关系区分。预告不会自行触发。调用方可读写 push.paused、push.speed。
- 仅演出层持有位移。到达 push.flow.duration() 后保持最后一帧，board.clear_push() 清除演出。切换主题、替换棋盘状态会清除旧引用。没有改动自动触发规则、关卡、判胜或存档。出界、穿过空洞或来向被格线墙挡住时，预演返回 false。若纸张先碰到[格线墙](walls.md)，预演保留原档位并停在墙前，push.distance 是实际可移动格数，已贴墙时为 0。不会结算同色合并、传送或连锁。
- 原版机身用项目已有的[素材生成器](../game/tools/blower_art.py)生成。[原版尺寸对比](blower-sizes.png)保留供参考。

## 复现

在仓库根目录运行，录制输出到空目录。截图使用隔离的临时存档与示例纸形，不登记关卡。

~~~sh
godot --headless --path game --editor --import --quit
godot --headless --path game --script res://tests/blower_check.gd
godot --path game --audio-driver Dummy --fixed-fps 24 --resolution 430x820 --script res://tests/capture_blower.gd -- ../.runtime/flow
ffmpeg -framerate 24 -i .runtime/flow/ocean/%03d.png -framerate 24 -i .runtime/flow/sky/%03d.png -filter_complex "hstack,split[a][b];[a]palettegen[p];[b][p]paletteuse=dither=none" -loop 0 .runtime/flow/preview.gif
~~~

原版机身录像仍可通过原场景的 --capture=绝对目录 参数生成。
