# scenes/ · 场景文件约定

上级：[../AGENTS.md](../AGENTS.md)。评审清单：[../review/05-美术与场景资源.md](../review/05-美术与场景资源.md)。

## 目录
- `scenes/world/`：`desert_level.tscn`、`ocean_level.tscn`、`dimension_level.tscn`（通用维度关卡，含 Enemies/Projectiles 等节点；脚本由根节点挂）。
- `scenes/forest/`：森林关卡（竞技场/护法/舞台，脚本 `forest_level.gd` / `level.gd`）。
- `scenes/temple/`：`temple.tscn`（3D 中殿 `SolarNave.glb` + `boss_seraph.tscn`、相机、墙/地面边界）。
- `scenes/enemies/`：普通怪、护法、机器人精英（`robot_shield/cannon/blade/bomb.tscn`）、BOSS（`boss_robot/boss_octopus/boss_seraph/boss_bear/boss_mystery.tscn`）、敌方弹体（`octopus_ink/robot_shell/acid_flask/rock.tscn`）。
- `scenes/player/`、`scenes/spells/`（`magic_bolt.tscn` 等）、`scenes/ui/`、`scenes/town/`、`scenes/props/`、`scenes/demo/`（退役演示）、`scenes/main.tscn`。

## 约束
- **场景只做装配**：节点树 + `ext_resource` 引用 + `@export` 覆盖值；业务逻辑写在 `scripts/` 对应脚本。
- 脚本路径 `path="res://scripts/...gd"` 必须存在；改场景后至少跑会加载它的套件（`make test-one SUITE=forest|desert|ocean|temple|dimension_flow`），`make lint-scripts` 保 GDScript 编译。
- 节点命名与脚本 `@onready var` / `$Node` / `get_node_or_null` 路径一致；重命名节点全局搜引用。关卡约定节点：`Enemies`、`Projectiles`（组 `projectile_container`）、`TempleGate`（运行时生成，不在 tscn 里）。
- 敌人场景里的 `max_health` / `contact_damage` / `power_scale` 会**覆盖脚本 `@export` 默认值**（`EnemyBase._ready` 用它们算血量/伤害）；改数值两处一起 grep。
- `.tscn` 文本保持 LF、UTF-8、无行尾空白（`make style` 检查）。
- 不把 `.godot/`、`build/`、临时探针场景提交；不要手改 `.import`。
- 2.5D 硬约定见 `docs/tech/技术约定.md`（广告牌 alpha_cut/offest、阴影 cull_mode、行走平面 y、河桥地面着色器）。
