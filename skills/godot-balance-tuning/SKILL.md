---
name: godot-balance-tuning
description: 在本项目（Mage Odyssey）里安全地改数值平衡：定位主角/法术/敌人/关卡难度/大招的数据源，成组调整并同步测试、文档数值表、HANDOFF 与安全扫描，最后 make check / make test 验收。
---
# 数值平衡调整（Mage Odyssey）

## 何时使用
- 用户要求「提高角色伤害 / 降低某维度难度 / 调整 BOSS 血量、伤害、冷却、倍率」。
- 新增主角、敌人、技能后需要把数值登记进文档与测试。

## 不适用
- 只改表现（特效/动画/颜色）不改数值 → 用美术验收类流程（`skills/godot-pixel-asset-acceptance/SKILL.md`）。
- 改键位/存档结构 → 走 `AGENTS.md`「常见任务 → 入口」与对应测试。

## 输入（先定位数据源，不要凭记忆）
| 改什么 | 文件 | 说明 |
| --- | --- | --- |
| 五位维度主角的法术（伤害/冷却/弹速） | `scripts/core/dimensions.gd` 的 `const HEROES` | 例：`damage`、`cooldown`、`speed`；由 `Dimensions.hero_mage(id)` 生成 `SpellData` |
| 森林法师元素弹 / 普攻 | `resources/spells/{ember,gale,ice,magic,basic}_bolt.tres` 的 `damage` | 微精灵 `.tres` 在 `resources/mages/` 引用它们 |
| 主角大招（O 键） | `scripts/core/hero_stats.gd` 的 `*_ULT_*` 常量 + 对应 `_<hero>_ultimate()` | 冷却 `ULT_COOLDOWN`、蓝耗 `ULT_MANA`、伤害/射程/宽度/击退/附加状态 |
| 敌人基础数值 | `scripts/enemies/<enemy>.gd` 的 `@export` 默认值 + `scenes/enemies/<enemy>.tscn` 的 `max_health`/`contact_damage` | 场景里显式写出的属性覆盖脚本默认值！改之前 grep 两处 |
| 关卡难度 | `scripts/world/desert_level.gd`（精英强度 `ELITE_BASE_SCALE`/`ELITE_SCALE_STEP`、刷怪参数）、`scripts/world/ocean_level.gd`（`SECTIONS` 的 `scale`）、`scripts/world/dimension_level.gd`（`spawn_interval_*`、`max_enemies`、`difficulty_power_max`） | 通用维度与专属维度的覆盖关系：子类 `_ready()` 里在 `super()` 前改字段 |
| BOSS 招式 | `scripts/enemies/boss_*.gd` 的 `@export`（伤害/间隔/数量/速度/阶段阈值） | 例：`boss_robot.gd`、`boss_octopus.gd` |

## 工作流
1. **确认范围与现状**：`git status` 看有无他人未提交改动（有就只 add 自己的文件，别覆盖）；读对应数据源与现有测试，列出要改的常量表。
2. **只改数据/常量**，不成组重构逻辑；每个数值改动都要能对应到一句话理由（用户要求或设计目标）。
3. **同步受影响测试**：`grep -rn "<旧数值>" tests/suites/*.gd docs/design/*.md tests/README.md`，逐处判断：
   - 断言期望值（例：`hero_ult_test` 的伤害数字、`desert_test` 的 BOSS 血量与精英 scale、`ocean_test` 的 `power_scale` 与墨汁发数）；
   - 新增 1~3 条断言把「新数值」钉住（如 BOSS 招式常量、角色伤害、刷怪参数）。断言数变化 → `make baseline`。
4. **同步文档数值表**：至少 `docs/design/关卡设计手册.md`（§2 能力卡、§3 DPS、§7.1 敌人表、§7.5/§7.6 关卡节奏、§10 速查）、`docs/design/玩法教学.md`、`tests/README.md`、`HANDOFF.md`（追加条目）；若属新维度/主角机制，`docs/design/设计说明.md` 也要看。
5. **验证**：受影响套件 `make test-one SUITE=desert|ocean|hero_ult` → `make baseline`（如断言数变了）→ `make check` → `make test` 全量；有安全相关工具改动再跑 `bash tools/security/run_security_scan.sh`。
6. **复扫/记录**：`python3 tools/code_stats.py`、`python3 tools/test_coverage_estimate.py` 可刷新作业材料数字（可选，若你改了统计口径才需要）。
7. **交付**：中文提交信息一句话，例如「角色伤害上调 + 沙漠/海洋难度各降一档」；报告里给出改前→改后对照表、测试结果、commit/push 状态。

## 护栏
- 断言期望值只能按**新规则手算**（例如 130→150、克火 ×2 → 300），不能用被测函数反推。
- 改场景 `.tscn` 里的 `max_health`/`contact_damage` 时确认脚本没有同时在 `_ready` 里覆写（`EnemyBase._ready` 用 `max_health` 算 `health`，`power_scale` 要在 `add_child` 前设）。
- 一次只调一个方向：既要「降难度」又要「提高角色伤害」是两次放大，文档里写清楚两者叠加后的结果。
- 不改 `tests/baseline.tsv` 的期望行来掩盖断言变动：只通过 `make baseline` 生成。
- 不 `git add -A`；不提交其他会话的改动。

## 输出
- 改动文件清单（数据源 + 测试 + 文档）。
- 数值对照表（旧 → 新）与影响范围（哪些关卡/角色/敌人）。
- 验证结果：受影响套件断言数、全量套件数与 FAIL 数、`make check` 结果、commit 与 push 状态。
