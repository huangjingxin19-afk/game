# 吹风机视觉试验台

在 Godot 4.7.2 打开 game/tests/blower_lab.tscn，按 F6。选择风向、档位、原生素材尺寸、纸形、间隔和播放速度后点「吹风」。再次点击会从起点重播。「单帧」每次推进 1/24 秒。

- [四向实录](blower-preview.gif)依次演示向右二档、向上一档、向左三档和向下二档。最后一组用断开共享边的同色纸片演示独立运动。
- [尺寸对比](blower-sizes.png)从左到右为 40、52、60 像素。试验台每格 46 像素，默认 52。机身锚定一格，轮廓允许越界。60 像素版可能覆盖木框或相邻格。
- 一至三档分别演示移动一至三格。间隔只计算空格。为保证完整位移，试验台会缩短过大的间隔并禁用放不下的选项。
- 手动演示只修改绘制位置。没有正式关卡、自动触发、碰撞结算、存档或连锁机关。纸片采用原棋盘纸纹，局部曲面形变与阴影由 blower_preview.gd 绘制。
- 素材根据用户提供的造型参考用原生像素绘图代码生成，未引入第三方美术。运行 python game/tools/blower_art.py 需要 Pillow。图集按尺寸、方向、档位分行，八列表示四叶扇旋转四分之一圈的八个相位。

从仓库根目录运行以下命令。录制时使用空目录，避免旧帧残留。

~~~sh
godot --headless --path game --editor --import --quit
godot --headless --path game --script res://tests/blower_check.gd
godot --path game --audio-driver Dummy --fixed-fps 24 --resolution 430x820 res://tests/blower_lab.tscn -- --capture=D:/test/.runtime/blower-demo
ffmpeg -framerate 24 -i .runtime/blower-demo/%03d.png -filter_complex "split[a][b];[a]palettegen[p];[b][p]paletteuse=dither=none" -loop 0 .runtime/blower-demo/preview.gif
~~~
