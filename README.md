# 纸间折影

第一章「森林遗迹」共十关。沿四个方向滑动折纸，让目标纸刚好覆盖同色虚线框。黄纸带有叶片记号，能协助开路，无须归位。

## 运行

使用 Godot 4.7.2 标准版导入 [game/project.godot](game/project.godot)，按 F5 运行。电脑上可用鼠标拖动，手机上使用触屏。

十关共用森林主题。轻点重叠格可循环切换纸层。可从暂停菜单回看已开放的教学。

[吹风机试验台](game/tests/blower_lab.tscn)用 F6 单独运行，能切换潮涌和阵风。[演示与接入说明](design-assets/blower.md)包含正式棋盘的调用方式。森林章不使用风浪机关。

[格线墙试验台](game/tests/wall_lab.tscn)用 F6 单独运行，能切换森林倒木、浅海礁脊和天空断崖，试折纸张或演示剪刀与风浪受阻。[实机动图与墙段配置](design-assets/walls.md)。

[森林十关实机截图、演示与求解报告](design-assets/forest/README.md)

在项目根目录按功能选择测试

```sh
godot --headless --path game --script res://tests/forest_check.gd
godot --headless --path game --script res://tests/blower_check.gd
godot --headless --path game --script res://tests/wall_check.gd
```

[关卡配置、主题资源与存档迁移](game/levels/README.md) · [机关结构、开发规范与接入示例](game/board/mechanisms/README.md)

一次折叠由 `board/fold_rules.gd` 检查合法性，由 `board/mechanisms/resolver.gd` 计算全部结果。单局只提交一次。画面按 `presentation/mechanism_player.gd` 顺序播放，各层绘制由 `presentation/mechanism_layers.gd` 调度。可编辑的机关资源位于 `levels/devices/`。路径均相对 `game/`。

## 设计文档

- [项目首页](项目首页.md)
- [移动端交互设计](折纸解谜-移动端交互设计.md)
- [旧五关与初版吹风机归档](https://github.com/huangjingxin19-afk/game/tree/archive/original-five)
- [开发方案](折纸解谜-开发方案.md)
- [音效与音乐清单](折纸解谜-音效与音乐清单.md)

赛事原始资料、已导出的安装包和演示等材料由本地单独保管。设计文档中指向这些材料或其他本机工程的链接在原工作区使用。
