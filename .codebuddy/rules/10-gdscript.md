---
description: GDScript 编码与架构约束（Godot 4.7.2）
globs: "**/*.gd"
alwaysApply: false
---
# GDScript 规则

- 静态类型优先：`var x: int`、`-> void`、`Array[Node3D]`；公开查询方法给 HUD/测试用，不暴露可变私有状态。
- 节点缓存：`@onready` 或 `_ready()` 里 `get_node_or_null` 一次；`_process` / `_physics_process` 热路径禁止反复 `get_node` / `load`。
- 固定资源用 `preload("res://…")` 常量；表驱动 `load(ART + id + ".png")` 的 id 只能来自代码常量/枚举（维度 id、技能 id、怪物 id），不能来自存档或外部输入。
- 边界：`scripts → 引擎/资源`；禁止引用 `res://tests/…`、`res://tools/…`。表现层（`scripts/ui/`、`scripts/fx/`）只读状态，冷却/血量/倍率由 `Skills` / `HeroStats` / `PlayerEffects` / `GameState` 等 core 单例算。
- 跨模块通信：`EventBus` 信号或公开方法；拿节点用组 `player` / `enemy` / `boss` / `interactable` / `projectile_container`；异步回调里用 `is_instance_valid()` 防御已释放节点。
- 输入只在入口读：`player/player.gd`、`player/player_spell_caster.gd`、`core/skills.gd`、`core/hero_stats.gd`、`core/spell_book.gd`、`ui/book_ui.gd` 等；动作名必须在 `project.godot` InputMap 中存在（O=大招/魔法书，J=元素/骨刺/手动远程，K=普攻/骨刀/卷轴，Q=专属技能）。
- 数值常量用 `const` / `@export` / 数据表（`Dimensions.HEROES`、`resources/spells/*.tres`、`HeroStats.*_ULT_*`）；改数值同步测试与文档（流程：`skills/godot-balance-tuning/SKILL.md`）。
- 敌人：继承 `EnemyBase` 并实现虚钩子（不要复制基类）；伤害走 `take_damage(amount, from_direction, knockback, hit_color)`；`power_scale` 在 `add_child()` 之前设；场景 `.tscn` 的 `max_health`/`contact_damage` 覆盖脚本默认值。
- 存档只通过 `SaveSystem` / `TempleProgress`（`user://`）；新增字段同步 `scripts/core/save_system.gd` 与 `tests/suites/save_system_test.gd`。
- 2.5D / 海洋约定：广告牌参数见上；海洋游泳关用 X/Y 平面（z=0），其它关用 X/Z 平面；新特效两者都支持（参考 `scripts/fx/ult_wave.gd`）。
- 写完跑 `make check`（含 `lint-scripts` 全量编译）与相关 `make test-one SUITE=…`。
