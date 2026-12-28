# scripts/core/ · 全局单例与规则层约定

上级：[../AGENTS.md](../AGENTS.md)。评审清单：[../../review/01-gdscript风格与架构.md](../../review/01-gdscript风格与架构.md)。

## 自动加载单例（`project.godot [autoload]`，名字即全局标识）
`EventBus` `GameState` `SaveSystem` `DialogueSystem` `Survival` `Mage` `Dimensions` `Statuses` `Skills` `SpellBook` `HeroStats` `TempleProgress` `SceneRouter` `DebugMode` `ForestPowers`（`DebugMode` 在 `scripts/debug/`）。

## 职责边界
- **纯规则/数据，不做表现**：这里不创建 UI/粒子（特效通过 `EventBus` 信号或由调用方播放）。冷却计时在这里，HUD 只读 `cooldown_left()` 这类查询。
- `game_state.gd`：玩家生命/法力/经验、`reset_all()`、`damage_player()`、`spend_mana()`、`heal_player()`；任何维度关卡共享。
- `hero_stats.gd`：维度主角专属数值（骨密度/骨龄/重生、含氧量/水温/酸碱度、泥量/湿度/养分）与 Q 技能、**O 键大招**（`*_ULT_*` 常量、`cast_ultimate()`、`ultimate_cooldown_left()`、`_<hero>_ultimate()`）；`has_melee()` 供施法分支判断（骷髅人）。**新增主角专属数值/大招改这里**。
- `dimensions.gd`：七个维度（含圣殿）的元数据 `const HEROES` / `DIMENSIONS`、`level_scene()`、`is_locked()`、`hero_mage()`（生成 `MageData`/`SpellData`）、关卡主题 `theme`。改主角伤害/冷却/弹速改 `HEROES`。
- `skills.gd`：团队四槽 `N 牧师 / M 战士 / I 勇者 / O 魔法师`；`activate(id)`；O 槽对 `HeroStats.has_ultimate()` 的主角走大招，其余走 `SpellBook.cast_active()`。
- `spell_book.gd`：书/卷轴装备、冷却、`cast_active()`、`release_active_scroll()`、`cast_weapon_scrolls()`；普通卷轴只认 K。
- `player_effects.gd`：倍率与状态聚合（`damage_scale()`、`zone_damage`、`swimming`、施法冷却/攻速系数、`cast_cooldown_scale()`、`attack_speed_scale()`）；表现层/敌人读它。
- `survival.gd` / `statuses.gd` / `timed_state.gd`：森林三维生存数值与状态集合（维度主角关卡会关掉 Survival，只保留元素相克与专属数值）。
- `save_system.gd`：存档读写（JSON、`user://`、原子写）；`temple_progress.gd`：通关记录、圣殿解锁与加成、`in_temple`/`source_dimension`；字段变化要同步 `tests/suites/save_system_test.gd` / `temple_level_test.gd`。
- `mage.gd` / `mage_data.gd` / `forest_powers.gd`：森林初始微精灵选择、加护、`active_spell()`、`set_hero(id)`/`set_loadout(0)`。
- `event_bus.gd`：全局信号集中定义；新增信号写在这里并 grep 现有同名用法。
- `scene_router.gd`：场景切换（`go_to(path, delay)`，测试用 holder 当 `current_scene` 时不打断）。

## 硬约束
- **不 `extends` 场景脚本**；core 之间可以互相调用公开方法，但避免循环依赖（`Dimensions` 不反向依赖表现层）。
- 不用 `OS.execute` / `HTTPRequest` / `str_to_var` / `Expression.execute`；文件只读写 `user://` 下白名单路径（`SaveSystem`、`TempleProgress`）。
- 单例 `_process(delta)` 只做计时/状态 tick；需要真实帧驱动的数值不要只在测试里手动调用才生效（"全绿但功能失效"坑）。
- 改键位：`skills.gd` 的 `_add(…, "O", …)`、`project.godot`、`tests/suites/input_map_test.gd`、README/玩法教学四处同步（O 槽由 E 改来，历史见 HANDOFF）。

## 验证
```bash
make test-one SUITE=hero_ult     # O 大招 / 手动攻击 / 键位
make test-one SUITE=ocean        # 海洋数值与关卡接线
make test-one SUITE=desert
make check
```
