# Godot 贴图导入设置（重要）

本包所有 PNG 必须用 **Nearest（无插值）** 过滤，否则 2px 描边会被插值成半透明软边，
破坏"无半透明"的硬边要求。

## 逐张设置（Godot 编辑器）

选中 `frames/` 下任意 PNG，在导入面板（Import 标签页）中设置：

| 选项 | 值 |
| --- | --- |
| Compress / 压缩模式 | **Lossless（无损）** 或 **VRAM Uncompressed** |
| Mipmaps / 各向异性过滤 | **Off** |
| Filter / 过滤 | **Nearest**（不用 Linear） |
| Premult Alpha | **Off** |
| Process/Fix Alpha Border | **Off**（帧边缘已是硬边，不需要修边） |

全部 21 张都要设。或者在 `项目设置 → 常规 → 渲染 → 文本ures` 里把默认过滤设为
**Nearest**，再用「项目设置 → 重新导入所有资源」批量套用。

## Sprite2D / Sprite3D 节点

| 属性 | 值 | 原因 |
| --- | --- | --- |
| `texture_filter` | **Nearest** | 保持像素锐利 |
| `alpha_cut` | **Discard** | 避免半透明边缘产生描边光晕 |
| `offset.y` | **64** | 128 画布，脚底在节点原点 |
| `centered` | **true**（默认） | 配合上面 offset 使用 |

Sprite3D 额外：`billboard = Enabled`（若角色需要始终面向镜头）、`alpha_cut = Discard`、
`shaded = false`（本资源是未打光的赛璐珞平涂，不需要受场景光照影响）。
