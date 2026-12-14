# Android 1.0.25 资源压缩记录

本目录位于 Godot 工程外，保留原始图标、字体、环境声和旧版备用曲。原始字体及派生字体的授权见 [OFL](../../game/ui_pixel/fonts/OFL.txt) 和 [上游授权](../../game/ui_pixel/fonts/LICENSES/)。

## 更新文字

从仓库根目录使用 Python 3 和 fonttools 4.69.1 执行以下命令，提交字库和新增文字。若源字体未覆盖某个字符，请检查手机系统字体回退。首次精简时，原字体缺少 ‹ › ✓，沿用已有回退。

    python design-assets/compact/subset_ui.py

脚本使用完整原版重新生成，扫描正式游戏内文字并预留 GB2312 一级汉字。运行时保留原文件路径，内部字体族名为 Paper Fold Pixel。检查新增语言和动态文本时需补充扫描范围。

## 音乐

所有曲目保持双声道 48 kHz。请从原始素材生成，不要反复转码游戏内文件。在临时工作目录使用 Node 运行 design-assets/music4/Source/music.cjs，输出 Masters 目录。使用 FFmpeg 9.0.2 的 libvorbis 编码，保留 OGG 导入文件内的循环设置。

| 原始输入 | game/assets/fold_audio 下的输出 | -q:a |
|---|---|---|
| Masters/forest.wav | bgm_forest_b.ogg | 3 |
| Masters/ocean.wav | bgm_ocean_b.ogg | 4 |
| Masters/sky.wav | bgm_sky_b.ogg | 4.4 |
| Masters/book.wav | bgm_book.ogg | 3.5 |
| Masters/journey.wav | journey.ogg | 4.5 |
| 本目录 amb_*.ogg | 同名环境音 | 1.25 |

原始发行版五首 OGG 位于 ../music4/Game。章节前半程、地图音乐及结算短曲维持原版本。未配置音乐时使用森林前半章曲目。桌面通用图标用 Godot Lanczos 缩放至 256×256，独立的 Android 自适应图层保持原样。
