# scripts/ · 游戏代码模块约定

适用范围：`scripts/**` 下所有 `.gd`。上级约定见 [../AGENTS.md](../AGENTS.md)，代码评审清单见 [../review/01-gdscript风格与架构.md](../review/01-gdscript风格与架构.md)，编码坑见 [../docs/tech/技术约定.md](../docs/tech/技术约定.md)。

## 边界（硬约束）
- 依赖方向：`scripts → 引擎 / res:// 资源`。**禁止**引用 `res://tests/…` 或 `res://tools/…`（测试和工具在箭头外侧）。
- 只放游戏代码；不放测试套件（`tests/suites/`）、不放工具脚本（`tools/`）、不放文档。
- 跨模块只走公开方法、组（`player` / `enemy` / `boss` / `interactable` / `projectile_container`）和 `EventBus` 信号；不要跨目录直接读写别人的私有字段（`_xxx`）。

## 目录分工
| 子目录 | 职责 | 详细约定 |
| --- | --- | --- |
| `core/` | 全局单例（autoload）与纯规则/数据：`EventBus` `GameState` `SaveSystem` `Dimensions` `Mage` `HeroStats` `Skills` `SpellBook` `Survival` `Statuses` `PlayerEffects` `TempleProgress` `SceneRouter` 等 | [core/AGENTS.md](core/AGENTS.md) |
| `player/` | 主角输入/移动、分件立绘 rig、施法器（自动/手动攻击、J/K/Q 手感） | [player/AGENTS.md](player/AGENTS.md) |
| `enemies/` | `EnemyBase` 基类与普通怪 / 护法 / 机器人精英 / 各 BOSS | [enemies/AGENTS.md](enemies/AGENTS.md) |
| `world/` | 关卡脚本、世界搭建、圣殿门与交互物 | [world/AGENTS.md](world/AGENTS.md) |
| `ui/` | HUD、菜单、背包/书页、对话框、主题等界面层 | [ui/AGENTS.md](ui/AGENTS.md) |
| `fx/` `spells/` `camera/` `debug/` `demo/` `props/` | 特效、弹体/法阵数据、相机、调试/演示与城镇摆件 | 遵循本文件通用约定；`demo/` 为退役演示，不要依赖 |

## 通用编码约束
- **静态类型**优先：`var x: int`、`-> void`、`Array[Node3D]`；公开查询方法（如 `ultimate_cooldown_left()`）供 HUD/测试读取，不暴露可变私有状态。
- **缓存节点**：`@onready var` 或在 `_ready()` 里 `get_node_or_null` 一次；热路径（`_process` / `_physics_process`）里禁止反复 `get_node` / `load`。
- **资源加载**：固定路径用 `preload` 常量；表驱动 `load(ART + id + ".png")` 只允许 id 来自代码常量/枚举（如维度 id、技能 id），**不得**来自存档/外部输入。
- **信号**：跨节点用 `EventBus`（`enemy_died`、`camera_shake_requested` 等）或方法回调; 回调里对已 `queue_free` 的节点用 `is_instance_valid()` 防御。
- **生命周期**：临时节点/特效自己负责 `queue_free`；`await get_tree().create_timer()` 之后先检查 `is_instance_valid(self)` 再用节点。
- **输入**：只在 `player/`、`skills.gd`、`hero_stats.gd`、`book_ui.gd` 等入口读 `Input`；动作名必须存在于 `project.godot` 的 InputMap，并同步 `tests/suites/input_map_test.gd` 与 README/玩法教学键位表（改键三处同步）。
- **数值**：常量提为 `const` / `@export` / 数据表（`Dimensions.HEROES`、`resources/spells/*.tres`）；改数值要同步测试与文档数值表（流程见 [../skills/godot-balance-tuning/SKILL.md](../skills/godot-balance-tuning/SKILL.md)）。
- **2.5D 硬约定**：广告牌 `billboard = ENABLED`、`alpha_cut = DISCARD`、`texture_filter = NEAREST`、`offset = (0, 高度/2)`；地面阴影 QuadMesh `cull_mode = DISABLED`；行走平面 `y ≤ 0.01`；海洋游泳关用 X/Y 平面（`z = 0`），其它关用 X/Z 平面。
- **存档**：只通过 `SaveSystem`（`save_game()/load_game()`）与 `GameState` 的序列化；新增字段同步 `scripts/core/save_system.gd` 与 `tests/suites/save_system_test.gd`。

## 改完必跑
```bash
make check                                                   # 术语/文档/风格/编译/CI pin
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://tools/check_scripts.tscn
make test-one SUITE=<相关关键词>                             # 例：forest / desert / ocean / hero_ult
make test                                                    # 全量
```
