# scripts/world/ · 关卡与世界脚本约定

上级：[../AGENTS.md](../AGENTS.md)。评审清单：[../../review/01-gdscript风格与架构.md](../../review/01-gdscript风格与架构.md)。

## 关卡脚本（每个关卡场景根节点挂一个）
| 关卡 | 场景 | 脚本 | 说明 |
| --- | --- | --- | --- |
| 森林 | `scenes/forest/*` | `forest_level.gd`（旧竞技场逻辑在 `level.gd`） | 选初始微精灵 → 护法战 → 四力+四护法开门；`_build_temple_gate()` 自建 `TempleGate`（`source_dimension="forest"`，封印中压暗） |
| 沙漠 | `scenes/world/desert_level.tscn` | `desert_level.gd`（`extends "res://scripts/world/dimension_level.gd"`） | 3 分钟 + 每 30s 机器人精英（`ELITE_SCENES` 循环，`ELITE_BASE_SCALE 0.85` + `ELITE_SCALE_STEP 0.10`）+ 铁骸巨像 BOSS；`_ready()` 在 `super()` 前覆盖刷怪参数（2.6→1.0s、上限 45、`difficulty_power_max 0.65`）；小怪退场 → `_begin_boss()` → 死后 `_spawn_temple_gate()` 置中 |
| 海洋 | `scenes/world/ocean_level.tscn` | `ocean_level.gd` | 侧视 3D 游泳（X 横 / Y 深 / z=0，`PlayerEffects.swimming`）；`SECTIONS` 三段（8/10/12 只，`scale` 0.85/1.0/1.15）；海流屏障只夹玩家；深度层 `PlayerEffects.set_zone()`；死亡冲刺/氧气由 `HeroStats`+`hero_stats` 管；BOSS 在 (62,-5)，死后 (62,-1.5) 放门；`_exit_tree` 复位 swimming/zone |
| 通用维度（污地/火山/冰川临时版） | `scenes/world/dimension_level.tscn` | `dimension_level.gd` | 2 分钟存活 + 30/60/90s 机器人精英 + 更易打的铁骸巨像（按 `Dimensions` 配置）；清空/读档恢复时 `_spawn_temple_gate()`（`source_dimension = Dimensions.current_id`） |
| 圣殿 | `scenes/temple/temple.tscn` | `temple_world.gd` + `temple_level.gd` | 3D 中殿 `SolarNave.glb` + `boss_seraph.tscn`；`TempleProgress.source_dimension` 决定带谁进；`temple_level.gd` 在 BOSS 死时补记通关 |
| 城镇/菜单 | `scenes/town/*`、`scenes/ui/*` | `town.gd` `room.gd` `world.gd` `micro_spirit_hall.gd` `moonwood.gd` 等 | 森林世界观场景与过场 |

- 世界搭建：`dimension_world.gd`（通用地表/天空/摆件，按 `Dimensions` 主题）、`ocean_world.gd`（海面/水下分层着色器）、`temple_world.gd`（加载 SolarNave.glb + 相机/墙）、`forest_art.gd` 类似装配层。表现层别写进关卡流程脚本。
- 圣殿门：`temple_gate.gd`（`Area3D`，组 `interactable`，`@export var source_dimension`）：
  - 美术：`assets/sprites/temple/gates/<id>.png`（六个维度 + 无来源按 forest）→ `PortalArt`（`Sprite3D`，billboard/alpha_cut DISCARD/NEAREST/无阴影、3.4m 高 `pixel_size=3.4/贴图高`、`offset=(0,高/2)`）；缺图回退原版 `GateMesh`；森林封印中美术 `SEALED_ART_MODULATE (0.5,0.55,0.68)` 压暗，`unlock()` 恢复白色。
  - 交互：`get_prompt()` → 「进入圣殿」/封印提示；`interact()` 弹两个选项（`_on_choice`：① 进圣殿 `TempleProgress.enter_temple`；② 回选关界面并 `mark_cleared`）。
- 交互物：`interactable.gd`、`door.gd`、`guardian_shrine.gd`、`hidden_cache.gd`、`spirit_shrine.gd`、`shop_keeper.gd`、`xp_orb.gd`；统一入组 `interactable`，`get_prompt()` + `interact()` 是契约。

## 约束
- 关卡只做「什么时候刷什么、何时进下一阶段、怎么收尾」；敌人行为在 `scripts/enemies/`，主角在 `player/`/`core/hero_stats.gd`。
- 刷怪落点查地形（`is_walkable()` 等）并保留落水兜底捞回；不要刷进河/出界。
- 阶段常量与 `level.gd` 对齐（`Phase {SURVIVE, BOSS, CLEARED, MYSTERY}`），HUD 靠它辨阶段。BOSS 入组 `boss`；精英提供 `current_elite()`。
- 存档：`to_dict()` / `restore_from(data)` 只存阶段/时间/进度；BOSS 节点不存，读档重建（血量恢复用 `boss_health` 并 clamp 1..max）。
- 改关卡节奏/数值后：`tests/suites/desert_test.gd` / `ocean_test.gd` / `dimension_flow_test.gd` / `temple_level_test.gd` 里有时序与倍率断言，同步期望并 `make baseline`。
- 不要改 `assets/sprites/temple/gates/` 的命名约定（文件名 = 维度 id）。

## 验证
```bash
make test-one SUITE=desert
make test-one SUITE=ocean
make test-one SUITE=dimension_flow
make test-one SUITE=temple
make test-one SUITE=forest
```
