# Code Review · 怪物逐帧 + UI 标准

> **历史文档（2026-11-21 前后的记录，仅作过程留档）**：术语与现状以 [GLOSSARY.md](../../GLOSSARY.md) 和 [README](../../README.md) 为准；文中出现的旧称（主法师 / 祝福法师 / 新森林 / 自检 / 沼泽 / 神殿 等）对照 GLOSSARY 的「术语迁移」。

- 固定点：4ee81f6
- 审查范围：4ee81f6...b2e9d63，随后修复到当前 HEAD
- Spec 来源：docs/怪物美术标准.md、docs/UI美术标准.md
- Standards 来源：无 CONTRIBUTING/CODING_STANDARDS；使用 Fowler smell baseline + 全局 AGENTS 工作约定

## Standards 轴

| 发现 | 判定 | 处理 |
| --- | --- | --- |
| 巨熊/？？？ offset 仍是 41/76，非帧高/2（64/80） | 硬违规 | 已修（b2e9d63 + 契约测试） |
| attack 在蓄势未结束时重播，违反“attack 单次” | 硬违规 | 已修（_one_shot_done） |
| pixel_size 四舍五入到 0.0234/0.0208 | 硬违规（轻微） | 已修成标准值 |
| 命中帧 attack_03/slam_04/roar_03 未绑定伤害 | 硬 spec gap | 明确延期到 §7.2 |
| UI 文档 8/9 类、Boss 居中、9-slice 12、Tooltip 无实现 | 文档不一致 | 已修正 |
| _build_frames 与 FrameActor.set_palette 重复 | 判断项 | 延期，记录在 ADR/§7.2 |
| _update_visual 需每个 _physics_process 调用 | 判断项（shotgun） | 已改为基类 _process 统一驱动 |
| 动作名字符串、_special_left 等命名 | 判断项 | 延期，记录 |
| tools/_monsters 调试打印 | 判断项（开发工具） | 保留，非玩家 UI |

## Spec 轴

- 6 个怪物帧集合、帧尺寸、12fps、Boss 特技、？？？ 4 动作：契约测试覆盖，298 PASS。
- 脚底 offset：测试首轮红（巨熊/？？？ 2 FAIL），修 64/80 后绿；这是本轮 TDD 的 red→green。
- 命中帧同步：硬 spec gap；代码伤害仍由计时器触发，未读 sprite.frame；已在 §7.2 降级为延期，不再宣称“已完全实装”。
- UI 标准：9 个界面尺寸与代码一致；仅上述文档 nits。
- 攻击重播：spec 要求 attack 单次；已修。

## 验证

- tests/suites/monster_contract_test.tscn：298 PASS / 0 FAIL。
- 全量：230 PASS（10 个测试场景）。
- tests/suites/forest_level_test.tscn：16 PASS。

## 结论

本次可合并的修复已落地：Boss offset、attack 单次、pixel_size、统一 _process 驱动、朝向统一、文档矛盾。
明确未做：命中帧与伤害同步、FrameBuilder 抽取、动作字符串枚举、UI Kit 接入；均已写入 ADR/标准，避免“看起来完成”。
