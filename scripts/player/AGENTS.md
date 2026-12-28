# scripts/player/ · 主角控制与施法约定

上级：[../AGENTS.md](../AGENTS.md)。评审清单：[../../review/01-gdscript风格与架构.md](../../review/01-gdscript风格与架构.md)。

## 文件职责
- `player.gd`（`CharacterBody3D`，组 `player`）：WASD/方向键移动（按相机换算）、闪避（Shift）、交互（F，组 `interactable`）、输入禁用（死亡/对话/UI 打开）、`move_speed` 等导出字段；挂 `Rig`、`SpellCaster` 子节点。
- `player_spell_caster.gd`（`Node3D`）：攻击与施法分流。
  - 森林（`_is_forest()`）：K 长按普攻（`BASIC_SPELL`，无元素、不推数值），J 单个/按住元素攻击（`Mage.active_spell()`，推三数值），Q 净化（`hero_skill`）。
  - 骷髅人（`HeroStats.has_melee()`）：K 手动骨刀（扇形 100°、2.6m、间隔 0.15s、×1.8）、贴身自动骨刀；J 骨刺（手动/按住）；Q 腐坏在 `HeroStats`。
  - 鲨鱼娘 / 泥人 / 火焰人 / 冰人：`HeroStats.hero_id == "shark"` 等走**手动远程**（J 单按/按住连发，`_manual_attack()`）；其余主角走自动施法分支（冷却到、有目标才放）。
  - 冷却各自独立：`_cooldown`（自动法术）、`_swing_cd`（骨刀）、`_basic_cd` / `_elemental_cd`（手动攻击）；`elemental_casts` / `basic_casts` 供测试读。
  - `cast_weapon_scrolls()`：每次普攻/手动攻击带动法器上祝福卷轴。
- `character_rig.gd` / `frame_actor.gd`：主角分件 rig 与帧动画（移动朝向/攻击/受击/死亡 flip 等）；测试通过公开方法 `_rig.set_palette("skeleton")` 等。

## 约束
- 只在 `player.gd` / `player_spell_caster.gd` / `hero_stats.gd` 里读 `Input`；动作名必须在 `project.godot` InputMap 中有（`elemental_attack`=J、`scroll_cast`=K、`hero_skill`=Q、`dodge`=Shift、`interact`=F…），键位表见 README/玩法教学，契约测试 `tests/suites/input_map_test.gd`。
- `HeroStats.can_attack()` / `PlayerEffects.is_stunned()` 等短路检查必须在施法前；死亡/昏迷/凡人不能出手。
- `_manual_attack()` 要经 `GameState.spend_mana()`、吃 `PlayerEffects.cast_cooldown_scale()` / `attack_speed_scale()`；手动攻击不要偷偷走自动分支（鲨鱼娘改手动就是加 `_shark_process()` 提前 return）。
- 新增手动主角：在 `_process()` 里放在自动分支**之前**分支 + `return`；在 `HeroStats.has_ultimate()` 里登记 O 大招；测试在 `tests/suites/hero_ult_test.gd` 补「不按不出手 / 按 J 出弹 / 按住连发 / 松开停火」。
- 施法朝向：`_update_facing()` 从移动方向更新 `_facing`；`_aim_enemy()` / `_aim_direction()` 目标在状态改变时重新取，不缓存在跨帧失效的节点上。
- 玩家不直接改敌人私有字段：用 `enemy.take_damage(amount, from_direction, knockback, hit_color)`；弹体走 `magic_projectile.gd` 场景 `scenes/spells/magic_bolt.tscn`。

## 验证
```bash
make test-one SUITE=forest        # 森林 K/J/Q
make test-one SUITE=skeleton      # 骷髅人骨刀/骨刺/翻转物理帧
make test-one SUITE=shark         # 鲨鱼娘数值与关卡接线
make test-one SUITE=hero_ult      # 手动攻击 + O 大招 + 键位
```
