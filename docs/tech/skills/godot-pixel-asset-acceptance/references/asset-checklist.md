# Godot 像素资产验收清单

## 通用

- PNG RGBA；透明底；无白边/黑边/品红残留。
- 最终像素：1 px = 0.022 m（森林环境）；UI 1x。
- 纹理过滤 Nearest；关闭 mipmaps；Alpha Cut（阴影/水/雾除外）。
- 立式 Sprite3D：pixel_size 0.022；offset.y = 画布高 / 2；billboard 轴正确；cast_shadow 0。
- tile：2×2 平铺无接缝；边缘无高对比花纹。
- 不烘焙文字/数字/阴影/地面/边框。
- 旧资源删除或明确保留；默认引用不能再指向旧图。

## 森林 P0 关键尺寸

| 资源 | 尺寸 | 备注 |
| --- | --- | --- |
| 松树 A/B/C | 96×192 | pixel 0.022；offset 96；三变体 |
| 灌木 A/B/C | 64×64 | 三变体；无碰撞 |
| 大石 A/B/C | 64×64 | 圆柱碰撞 r0.62 |
| 小石 A/B/C | 16×16 / 24×16 | 贴花；无碰撞 |
| 树桩 | 64×52 | offset 26 |
| 栅栏 | 64×64 | 碰撞盒 1.3×1.4×0.35 |
| 路牌 | 48×64 | 新场景；offset 32 |
| 草地 | 56×56 | shader repeat 56×28 |
| 土路 | 128×128 | shader repeat 36×18 |
| 河岸 | 64×32 | 透明 |
| 主体水 | 128×128 | 6 帧；8 FPS；不透明 |
| 浅滩 | 128×128 | 62% alpha |
| 泡沫 | 32×16 | 4 帧 |
| 高光 | 128×128 | 4 帧 |
| 阴影 blob | 64×32 | 28% alpha |

## UI 关键尺寸

| 资源 | 尺寸 | 备注 |
| --- | --- | --- |
| 表盘底 | 72×84 | 圆心 (36,42)；缺口在下 |
| 色环 | 宽 4px | 低/中/高三段；不盖金边 |
| 指针 | 6×26 | 底端 pivot |
| 图标 | 24×24 | 显示 14；标签左侧 |
| XP 轨/填充/升级 | 96×96 | 5px 环；正上方起顺时针 |

## 验收命令

- Godot headless import
- tests/suites/forest_level_test.tscn
- tools/_uishot.tscn
- tests/suites/monster_contract_test.tscn
- 全量测试 10 个场景
- git status --short（确认只 stage 自己的文件）
