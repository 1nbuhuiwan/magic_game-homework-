# scripts/enemies/ · 敌人与 BOSS 模块约定

上级：[../AGENTS.md](../AGENTS.md)。评审清单：[../../review/01-gdscript风格与架构.md](../../review/01-gdscript风格与架构.md)。

## 文件职责
- `enemy_base.gd`（`EnemyBase`）：所有敌人的基类 —— `max_health` / `health` / `contact_damage` / `power_scale` / `element` / `xp_reward`、组 `enemy`（BOSS 另外入组 `boss`）、`take_damage(amount, from_direction, knockback, hit_color)`、`is_dead()`、`retreat()`、受击闪烁/动画/击退、`direction_to_player()`（游泳模式把竖直分量编码进返回向量 z，基类把 `velocity.z` 映回 `velocity.y`）。
- 普通怪：`slime.gd` 史莱姆、`goblin.gd` 哥布林（远程扔石头）、`beast.gd` 野兽（冲锋）、`acid_spitter.gd` 喷酸怪（海洋专属，清空酸碱度）——都 `extends EnemyBase`。
- 护法（森林）：`guardian_archmage.gd` `guardian_idol.gd` `guardian_soul.gd` `guardian_tree.gd` `guardian_undying.gd`。
- 机器人精英（沙漠/通用维度）：`robot_elite.gd`（`extends EnemyBase`，公共精英逻辑）→ `robot_shield.gd`（盾卫：正面 25% 伤害、背后全额）、`robot_cannon.gd`（重炮：平时 35%、蓄力 220%）、`robot_blade.gd`（刀轮：平时 100%、过热 240%）、`robot_bomb.gd`（自爆：引信内打掉不炸）。
- BOSS：`boss_robot.gd`「铁骸巨像」（重踏/炮幕/冲撞，半血二阶段）、`boss_octopus.gd`「克苏鲁大章鱼」（触手/墨汁/漩涡，X/Y 平面）、`boss_seraph.gd`（`extends "res://scripts/enemies/boss_bear.gd"`，六翼太阳审判者，复用熊 BOSS 的砸地/咆哮）、`boss_bear.gd`（森林巨熊）、`boss_mystery.gd`（剧情演员）。
- 投射物：`enemy_projectile.gd`（普通弹）；`octopus_ink.tscn`、`robot_shell.tscn`、`acid_flask.tscn` 等场景在 `scenes/enemies/`，脚本挂在场景根上，容器在关卡里（组 `projectile_container`）。

## 约束
- **数值两处对照**：`scripts/enemies/<id>.gd` 的 `@export` 默认值 + `scenes/enemies/<id>.tscn` 里的显式属性（`max_health`、`contact_damage` 等）。改血量/伤害先 grep 两处，以场景为准；`power_scale` 必须在 `add_child()` **之前**设（`EnemyBase._ready()` 用它放大血量/伤害/经验）。
- 新敌人继承 `EnemyBase`，实现 `_update_movement(delta)` / `_attack()` 等虚钩子（参考 `slime.gd`/`robot_shield.gd`）；不要复制粘贴整基类。
- 攻击统一 0.45s 蓄势预警（泛白可被 Shift 处决打断）：`attack_windup`、`is_winding_up()` / `cancel_windup()`。
- 技能/伤害走 `take_damage(amount, from_direction, knockback, hit_color)`，不要直接改 `health`；表现特效用 `HitBurst` / `DamageNumber.spawn(get_tree().current_scene, …)`。
- 游泳关卡（`PlayerEffects.swimming`）：方向/命中判定用 X/Y 平面（z=0）；BOSS 可在深海游动；普通怪在 `ocean_level` 被夹在 `y >= ENEMY_DEEP_LIMIT`。
- 怪物契约（帧目录、动画名、显示名、monster_id）由 `tests/suites/monster_contract_test.gd` 全量校验；新增/改动作帧必须同步该套件。

## 验证
```bash
make test-one SUITE=monster_contract    # 帧契约（最大套件）
make test-one SUITE=desert              # 四精英倍率/BOSS
make test-one SUITE=ocean               # 章鱼 BOSS / 喷酸怪
make test-one SUITE=guardian            # 护法
make test-one SUITE=skeleton
```
