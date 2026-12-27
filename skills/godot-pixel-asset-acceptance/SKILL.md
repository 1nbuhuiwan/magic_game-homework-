---
name: godot-pixel-asset-acceptance
description: 在 Godot 像素风项目中验收并实装新的 UI/环境/角色/传送门美术资源：读美术标准→盘点尺寸透明底→导入→接线（独立装配层优先）→实机截图→全量测试→文档同步；引用 references/ 的命令与资产检查清单。
---
# Godot 像素美术验收与实装

## 何时使用
- 拿到新的 UI Kit、环境/地形素材、角色/怪物/传送门立绘包或怪物帧包，需要进 Godot 项目并接进场景/关卡。
- 需要校验尺寸、透明底、调色板、pivot、`pixel_size`、tile 无缝、HUD 对齐和广告牌朝向。
- 需要产出可验收的实机截图、测试结果和美术标准文档更新。

## 不适用
- 纯 3D 建模 / 非像素风 / 重做玩法逻辑的任务（走对应的 `docs/tech/开发指南.md` 配方）。
- 没有美术标准、没有目标场景坐标的任务：先补标准或向用户确认，不要直接缩图硬塞。

## 输入
- 美术包 zip 或目录（例如 `build/Temple-Gates-Art.zip`、`assets/sprites/...`）。
- 对应标准（按品类选）：`docs/art/角色美术标准.md`、`docs/art/怪物美术标准.md`、`docs/art/UI美术标准.md`、`docs/art/森林环境美术标准.md`、`docs/art/海洋关卡美术标准.md`、`docs/art/圣殿美术标准.md`、`docs/art/AI生图美术规范.md`、`docs/art/fx/技能特效美术规范.md`。
- 目标脚本/场景：`scripts/world/*level.gd`、`scripts/ui/hud.gd`、`scripts/fx/*.gd`、`scripts/world/temple_gate.gd` 等；当前测试命令与基线。
- 参考：[references/commands.md](references/commands.md)（导入/验证命令）、[references/asset-checklist.md](references/asset-checklist.md)（逐项检查清单）。

## 工作流
1. **读标准**：确认画布/世界尺寸、透明底、调色板、pivot、广告牌参数（`pixel_size`、`offset`、`billboard`、`alpha_cut`、`texture_filter`）、目标目录与命名。
2. **盘点资源**（只读）：用 PIL 打印每张图的尺寸/模式/透明 bbox，检查边缘透明、是否有旧图混入、是否与包内预览/提示词一致。参考 `references/commands.md`。
3. **落位与导入**：只复制到标准指定目录（如 `assets/sprites/temple/gates/<id>.png`）；运行 `make import`（或 `$GODOT --headless --path . --import`）生成 `.import`；提交图片与 `.import`。
4. **接线**：优先独立装配层/数据映射（如 `temple_gate.gd` 的 `_art_dimension()` + `PortalArt`），避免改共享 shader/别的模块正在改的文件；保留旧逻辑分支作为缺图回退（`_build_original_art()`）。
5. **实机验证**：写临时探针场景（`tools/_xxxprobe.gd/.tscn`，用完删除）载入真实关卡/场景截图到 `user://`；肉眼检查比例、遮挡、对齐、亮度、名称/标签位置；必要时补充实机截图到 `docs/screenshots/` 并更新美术标准文档。
6. **回归**：为映射/尺寸/回退分支补/改断言（例：`temple_gate_choice_test._case_gate_art()`；`make test-one SUITE=temple_gate`）；`make baseline`（断言数变时）；
   `make check` → `make test` 全量。
7. **交付**：中文一句话提交（只 stage 自己的文件）；报告改动、截图路径、测试结果、commit/push 状态；删除临时探针脚本。

## 护栏
- 并发：不 `git add -A`；不覆盖别人正在改的文件；临时工具用完删。
- 尺寸：AI 大图不要直接缩进场景/包体；先按标准尺寸（Nearest + 量化）裁好。
- 透明：不要白边/黑边/品红残留；阴影/水层按标准例外处理。
- 像素：`texture_filter = NEAREST`、关 mipmaps；不要抗锯齿/模糊/渐变。
- 广告牌被压扁/沉到地下 → 检查 `billboard`/`alpha_cut`/`offset = (0, 高度/2)`；阴影从上方看不见 → QuadMesh `cull_mode = DISABLED`。
- 验收：没有实机截图、没有测试证据、没有文档同步，不算完成。

## 输出
- 新资产目录 + `.import`（+ 必要时 `docs/screenshots/` 截图）。
- 装配脚本/场景 diff（含缺图回退分支）+ 对应测试断言。
- 美术标准/文档更新（目录、尺寸、用途、预览图）。
- 验收记录：测试套件断言数与 FAIL 数、commit 与 push 状态。
