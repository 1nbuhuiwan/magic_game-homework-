# 01 · GDScript 风格与架构（`scripts/**/*.gd`）

加载条件：改动涉及 `scripts/` 下的 `.gd`。配套：`docs/tech/技术约定.md`、`docs/tech/开发指南.md`、`scripts/AGENTS.md`。

## 检查项（逐条打勾）

### A. 边界与依赖（主要/阻断）
- [ ] 依赖方向：`scripts/ → 引擎/资源`；**不引用** `tests/`、`tools/`（`grep -rn "res://tests\|res://tools" scripts/` 应为空）。
- [ ] 单例（autoload）职责不混：数值/规则在 `scripts/core/`；表现层（`ui/`、`fx/`）只读状态、不自己算冷却/血量。
  例：冷却由 `Skills` / `HeroStats` / `PlayerEffects` 管，`hud.gd` 只读 `cooldown_left()`。
- [ ] 一个系统一个入口：新战斗/技能机制走 `HeroStats`（主角专属）、`Skills`（团队技能）、`PlayerEffects`（倍率/状态）——不要另起平行变量。

### B. 类型与命名（次要→主要）
- [ ] 变量/返回值尽量静态类型（`var x: int`、`-> void`）；`Array[Node3D]` 优于无类型数组。
- [ ] 节点查找一次并缓存（`@onready` / `_ready` 里 `get_node_or_null`）；**禁止每帧 `get_node` + `load`**（热路径性能）。
- [ ] 资源优先 `preload("res://…")` 常量；动态 `load()` 只用于表驱动命名（如 `ART + id + ".png"`），路径必须来自代码内白名单/常量，不得来自存档或外部输入。
- [ ] 命名与 GLOSSARY 一致（维度/主角/技能/资源名用现行词，避免旧称；`make terms` 会查文档，代码命名同样保持一致）。

### C. 信号与耦合（主要）
- [ ] 跨模块通信优先 `EventBus` 信号（`EventBus.enemy_died`、`camera_shake_requested` 等）或明确的方法接口；不要跨层直接改别人的私有字段。
- [ ] 拿节点用组：`get_tree().get_first_node_in_group("player")` / `"enemy"` / `"interactable"`；改组成员关系时检查所有用法。
- [ ] 回调里用 `is_instance_valid()` 防御已释放节点（`queue_free` 后同帧可能还有信号/计时器）。

### D. 每帧逻辑与物理（主要）
- [ ] 物理在 `_physics_process`，UI/动画计时在 `_process`；不要在 `_process` 里改 `velocity` 后指望碰撞正确。
- [ ] 每帧创建节点/材质要池化或 `queue_free` 配对；临时特效必须设生命周期（`await get_tree().create_timer(...)` 或 `queue_free` 定时）。
- [ ] 暂停/死亡/昏迷路径要短路：参考 `player_spell_caster._process()` 的 `PlayerEffects.is_stunned()`、`HeroStats.can_attack()` 检查。

### E. 2.5D 项目硬约定（阻断，详见 `docs/tech/技术约定.md`）
- [ ] 广告牌：`billboard = ENABLED`、`alpha_cut = DISCARD`、`texture_filter = NEAREST`、底部对齐 `offset = (0, 高度/2)`。
- [ ] 地面阴影 QuadMesh `cull_mode = DISABLED`；角色脚底平面 `y ≤ 0.01`；河/桥画在地面着色器上。
- [ ] 海洋游泳关：X 为横、Y 为深（`z=0`），距离判定用 X/Y 平面；其它关卡用 X/Z 平面——新特效要同时支持（参考 `scripts/fx/ult_wave.gd`）。
- [ ] 新增 `.gd` 能被 `make check` 的 `lint-scripts` 编译通过；新增场景 `.tscn` 的 `ext_resource` 路径存在。

### F. 可测性与数据（主要）
- [ ] 数值常量提为 `const` / `@export` / 数据表（`Dimensions.HEROES`、`resources/spells/*.tres`），不要魔法数字散落；改数值要同步测试与文档数值表。
- [ ] 需要复用的状态提供公开查询方法（`ultimate_cooldown_left()` 之类），测试走公开接口而不是摸私有字段。
- [ ] 存档字段变化必须同步 `scripts/core/save_system.gd`（或 `temple_progress.gd`）与对应存档测试（`save_system_test`）。

## 常用命令
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://tools/check_scripts.tscn   # 全量脚本编译
make check        # 术语/文档/风格/编译/CI pin
make test-one SUITE=<关键词>
```
