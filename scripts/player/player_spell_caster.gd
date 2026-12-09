extends Node3D
## 法术施放器。
##
## 森林（Sylwen）：**K 长按自动普攻**（无元素、不推三数值），
## **J 单按一次元素攻击 / 长按自动元素攻击**（用初始微精灵的属性）。
## 沙漠/海洋/污地/火山/冰川的维度主角仍走原来的自动施法/骨刀分支。
##
## 冷却一到就放法术：优先打前方锥内最近的敌人，锥里没人再退回全场最近。

enum AimMode {
	NEAREST_ENEMY,   ## 自动锁定最近的敌人
	MOVE_DIRECTION,  ## 朝当前朝向丢
}

## 无元素普通攻击：不推三数值。
const BASIC_SPELL := preload("res://resources/spells/basic_bolt.tres")

@export var aim_mode: AimMode = AimMode.NEAREST_ENEMY
@export var acquire_range: float = 14.0
@export var muzzle_height: float = 0.9
## 升级多出来的那些弹丸威力打几折。
## 1.0 = 每颗都是满伤，升级收益最爽；调小一点可以让"变散弹"涨得没那么猛。
@export_range(0.2, 1.0, 0.05) var extra_pellet_damage_scale: float = 1.0

## 骷髅人的骨刀：够得着就贴身斩杀，够不着才丢骨刺（见 _process 里的分支）。
## **只有斩杀才算换新骨**，所以这个射程其实就是"骨密度的回本距离"。
const MELEE_RANGE := 2.6
## 骨刀**没有技能冷却**，只有这么长一个挥刀间隔（= 高攻速）。
## 再短就不是"攻速高"，而是按住 K 一秒砍 60 刀了。
const MELEE_SWING_INTERVAL := 0.15
const MELEE_DAMAGE_MULT := 1.8
## 重做后的近战是**扇形扫击**：以主角为圆心、朝 _facing、半径 MELEE_RANGE、
## 张角 MELEE_ARC_HALF_DEGREES×2，范围内的敌人**全部**吃一刀。
## 不再“挑一个目标 + 朝它画一道弧光” —— 那套会生成跟角色脱节的月牙
## （用户报的“远处/背后出现很大特效”）。重做后近战**不生成任何特效节点**。
const MELEE_ARC_HALF_DEGREES := 100.0

var _cooldown: float = 0.0
## 手动斩杀的挥刀间隔（K 键）。和法术冷却各走各的。
var _swing_cd: float = 0.0
## 森林：K 普攻和 J 元素攻击各自冷却。
var _basic_cd: float = 0.0
var _elemental_cd: float = 0.0
var _facing: Vector3 = Vector3.FORWARD
## 森林 K/J 已成功施放次数（测试/调试用）。
var basic_casts: int = 0
var elemental_casts: int = 0


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_swing_cd = maxf(0.0, _swing_cd - delta)
	_basic_cd = maxf(0.0, _basic_cd - delta)
	_elemental_cd = maxf(0.0, _elemental_cd - delta)
	_update_facing()
	if PlayerEffects.is_stunned():
		return
	# 骷髅人长成凡人之后交不出手（见 HeroStats）
	if not HeroStats.can_attack():
		return

	# 森林：完全手动。K 普攻；J 单按一次、按住自动按冷却连发。
	if _is_forest():
		_forest_process(delta)
		return

	# K：手动挥骨刀。**不看法术冷却**，只受那个很短的挥刀间隔限制，
	# 所以可以一直按着砍（高攻速）。够不着就是空挥。
	if HeroStats.has_melee() and Input.is_action_just_pressed("scroll_cast") \
			and _swing_cd <= 0.0:
		_swing_cd = _swing_interval()
		_melee_swing()

	if _cooldown > 0.0:
		return

	var spell := current_spell()
	if spell == null:
		return

	# 没有目标就不放。以前这里会朝默认方向空放，把蓝耗光了都打不到人。
	var target := _aim_enemy()
	if aim_mode == AimMode.NEAREST_ENEMY and target == null:
		_cooldown = 0.0     # 保持待发，敌人一进范围立刻能打
		return

	# 骷髅人两套攻击：前方扇形里够得着 → 骨刀（换新骨，骨密度涨）；
	# 够不着 → 骨刺（远程，每次都会掉骨密度）。手动那套见上面的 K。
	#
	# **只要扇形里有目标就 return**（哪怕挥刀间隔还没到）：不然挥刀间隔里会
	# 顺手漏一根骨刺出去，它那个长冷却反过来把骨刀卡成 1 秒才一刀。
	if HeroStats.has_melee() and _has_melee_target():
		if _swing_cd <= 0.0:
			_swing_cd = _swing_interval()
			_melee_swing()
		return

	if not GameState.spend_mana(spell.mana_cost):
		return

	var power := power_scale()
	_aim_target = target
	# 冷却 = 法术本身的冷却 × 过热惩罚 ÷ 攻速（失温拖慢、狂热加快）。
	_cooldown = spell.cooldown * PlayerEffects.cast_cooldown_scale() \
			/ PlayerEffects.attack_speed_scale(spell.element)

	# 自己的法术推动自己的数值。
	for stat_id in spell.self_push:
		Survival.push(str(stat_id), float(spell.self_push[stat_id]) * power)

	# 抡一下法杖（武器挂在手上，所以挥手臂就够了）
	var rig := get_parent().get_node_or_null("Rig")
	if rig != null and rig.has_method("play_attack"):
		rig.play_attack()
	_cast(spell, power)
	# 远程是吃老本：每放一次骨刺，骨密度掉一点
	HeroStats.note_ranged_shot()
	# 维度主角的旧自动攻击仍会带动杖上祝福卷轴。
	SpellBook.cast_weapon_scrolls()


func _is_forest() -> bool:
	return Dimensions.current_id == Dimensions.DEFAULT_ID and not HeroStats.active()


var _purify_cd: float = 0.0


func _forest_process(delta: float) -> void:
	_purify_cd = maxf(0.0, _purify_cd - delta)
	# Q：净化咒（清负面 + 照亮灵魂护法 + 解除法术沉默）
	if Input.is_action_just_pressed("hero_skill") and _purify_cd <= 0.0:
		_purify()
	# K：长按自动普通攻击，无元素、不推三数值。
	if Input.is_action_pressed("scroll_cast") and _basic_cd <= 0.0:
		_forest_attack(BASIC_SPELL, false, true)
	# J：单按一次；按住时冷却一到就继续放。
	if Input.is_action_pressed("elemental_attack") and _elemental_cd <= 0.0:
		_forest_attack(Mage.active_spell(), true, false)


func _forest_attack(spell: SpellData, push_stats: bool, is_basic: bool) -> void:
	if spell == null:
		return
	if not GameState.spend_mana(spell.mana_cost):
		return
	_aim_target = _aim_enemy()
	var cd := spell.cooldown * PlayerEffects.cast_cooldown_scale() \
			/ maxf(0.2, PlayerEffects.attack_speed_scale(spell.element))
	if is_basic:
		_basic_cd = cd
		basic_casts += 1
	else:
		_elemental_cd = cd
		elemental_casts += 1
	# J 元素攻击推动三数值；K 普攻绝不推。
	if push_stats:
		for stat_id in spell.self_push:
			Survival.push(str(stat_id), float(spell.self_push[stat_id]))
	var rig := get_parent().get_node_or_null("Rig")
	if rig != null and rig.has_method("play_attack"):
		rig.play_attack()
	_cast(spell, 1.0)


## 手动那一刀（K）走这里。重做版：一次**扇形扫击**，方向永远是 _facing。
##
## 为什么不再“选一个目标”：旧版选完目标就朝它画一道 2.6m 的月牙，目标在背后
## 或稍远时，那道月牙看起来就跟角色脱节 —— 用户报过四次“远处/背后出现很大特效”。
## 现在判定和表现都以主角自己为原点，没有任何能跑偏的节点。
func _melee_swing() -> void:
	var dir := _facing
	if dir.length_squared() < 0.001:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	var rig := get_parent().get_node_or_null("Rig")
	if rig != null and rig.has_method("play_attack"):
		rig.play_attack()
	_melee_sweep(dir)
	# 表现：一道贴在主角身下的扇形短弧（锚死；约束见 scripts/fx/melee_sweep.gd）
	var element := Mage.active_element()
	var tint := Elements.tint(element) if element != Elements.Kind.NONE else Color(0.96, 0.94, 0.86)
	MeleeSweepFx.spawn(get_parent() as Node3D, dir, MELEE_RANGE,
			Color(minf(tint.r, 1.0), minf(tint.g, 1.0), minf(tint.b, 1.0), 1.0))


## 挥刀间隔：攻速越快间隔越短。没有技能冷却，只有它。
func _swing_interval() -> float:
	return MELEE_SWING_INTERVAL / maxf(0.2, PlayerEffects.attack_speed_scale())


## 自动挥刀要不要出手：前方扇形里有没有够得着的敌人。
func _has_melee_target() -> bool:
	return _nearest_enemy_in_arc(MELEE_ARC_HALF_DEGREES, MELEE_RANGE) != null


## 扇形扫击：以主角为圆心、朝 dir、半径 MELEE_RANGE、半角 MELEE_ARC_HALF_DEGREES，
## 范围内的敌人全部吃一刀，返回砍到几个。
## **这里不生成任何特效节点** —— 只有挥臂动作 / 受击闪白 / 飘字 / 震屏。
func _melee_sweep(dir: Vector3) -> int:
	var spell := current_spell()
	var base := spell.damage if spell != null else 10.0
	var element := Mage.active_element()
	var cos_limit := cos(deg_to_rad(MELEE_ARC_HALF_DEGREES))
	var hits := 0
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node3D
		if enemy == null:
			continue
		var offset := enemy.global_position - global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance < 0.001 or distance > MELEE_RANGE:
			continue
		if dir.dot(offset / distance) < cos_limit:
			continue
		# 尸体不再吃刀，也不该再算"击杀"（审查 S2：连砍会反复回退骨龄）
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		var kind: Variant = enemy.get("element")
		var defender: int = kind if kind != null else -1
		var before: Variant = enemy.get("health")
		var was_alive: bool = before == null or float(before) > 0.0
		var damage := base * power_scale() * PlayerEffects.damage_scale() * MELEE_DAMAGE_MULT \
				* Elements.effectiveness(element, defender)
		enemy.take_damage(damage, dir, 3.0, Elements.effectiveness_color(element, defender))
		# take_damage 当场结算，所以这里读到的 health 就是这一刀之后的结果
		var left: Variant = enemy.get("health")
		if was_alive and left != null and float(left) <= 0.0:
			HeroStats.note_melee_kill()
		hits += 1
	if hits > 0:
		EventBus.camera_shake_requested.emit(0.14, 0.12)
	return hits


func current_spell() -> SpellData:
	return Mage.active_spell()


func power_scale() -> float:
	return 1.0


func _update_facing() -> void:
	var owner_body := get_parent() as CharacterBody3D
	if owner_body == null:
		return
	var flat := Vector3(owner_body.velocity.x, 0.0, owner_body.velocity.z)
	if flat.length_squared() > 0.04:
		_facing = flat.normalized()


var _aim_target: Node3D = null


func _aim_direction() -> Vector3:
	if aim_mode == AimMode.NEAREST_ENEMY:
		var target := _aim_target
		if target != null:
			var to_target := target.global_position - global_position
			to_target.y = 0.0
			if to_target.length_squared() > 0.001:
				return to_target.normalized()
	return _facing


func _nearest_enemy() -> Node3D:
	var best: Node3D = null
	var best_distance := acquire_range
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node3D
		if enemy == null:
			continue
		var distance := global_position.distance_to(enemy.global_position)
		if distance < best_distance:
			best_distance = distance
			best = enemy
	return best


func _cast(spell: SpellData, power: float) -> void:
	if spell.projectile_scene == null:
		push_warning("法术 '%s' 没有配置弹体场景。" % spell.display_name)
		return

	var direction := _aim_direction()
	var origin := global_position + Vector3.UP * muzzle_height
	# 局内等级越高，一次打出去的弹丸越多 —— 1、3、5、7……
	# 排布**不是一上来就围成一圈**：先是一束扇形，越升越宽，最后才接成整圈。
	var level := GameState.level
	var base_count := maxi(1, spell.projectile_count)
	var count := Progression.projectile_count(base_count, level)
	var extra := maxi(0, count - base_count)
	# 多出来的弹丸按折数算威力；折数填 1.0 时这个系数正好是 1。
	var pellet_power := power * (float(base_count) + float(extra) * extra_pellet_damage_scale) \
			/ float(count)
	# 过湿会打滑：每发都抖一下，抖多少跟着湿度走（不湿时是 0）。
	var wobble := deg_to_rad(spell.spread_degrees) \
			* maxf(0.0, PlayerEffects.spread_scale() - 1.0)
	var step := Progression.pellet_step_radians(count)
	# 以瞄准方向为中心铺开，所以最中间那一发正好对准目标。
	var middle := float(count - 1) * 0.5
	for i in count:
		var angle := step * (float(i) - middle)
		if wobble > 0.0:
			angle += randf_range(-wobble, wobble)
		_spawn_projectile(origin, direction.rotated(Vector3.UP, angle), spell, pellet_power)


func _spawn_projectile(origin: Vector3, direction: Vector3, spell: SpellData,
		power: float) -> void:
	var projectile := spell.projectile_scene.instantiate()
	var parent := get_tree().get_first_node_in_group("projectile_container")
	if parent == null:
		parent = get_tree().current_scene
	if parent == null:
		return
	parent.add_child(projectile)
	if projectile is Node3D:
		(projectile as Node3D).global_position = origin
	if projectile.has_method("set_element"):
		projectile.set_element(spell.element)
	if projectile.has_method("launch"):
		# 等级越高弹速越快，Progression 里封顶 34，避免无限加速。
		var shot_speed := Progression.projectile_speed(spell.projectile_speed, GameState.level)
		projectile.launch(direction, spell.damage * power * PlayerEffects.damage_scale(),
				spell.projectile_lifetime, shot_speed)

## 自动施法（弹体）的瞄准锥半角（度）：挑目标优先取锥内最近的敌人，
## 锥里空了才退回全场最近 —— 所以不会“背对着怪完全不还手”。
const AIM_CONE_DEGREES := 100.0


## 以 _facing 为中心的扇形里、max_distance 内最近的敌人；没有就返回 null。
## 只按水平面算夹角。近战扫击和弹体瞄准共用它。
func _nearest_enemy_in_arc(half_degrees: float, max_distance: float) -> Node3D:
	var facing := Vector3(_facing.x, 0.0, _facing.z)
	if facing.length_squared() < 0.001:
		return null
	facing = facing.normalized()
	var cos_limit := cos(deg_to_rad(half_degrees))
	var best: Node3D = null
	var best_distance := max_distance
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node3D
		if enemy == null:
			continue
		var offset := enemy.global_position - global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance < 0.001 or distance >= best_distance:
			continue
		if facing.dot(offset / distance) < cos_limit:
			continue
		best_distance = distance
		best = enemy
	return best


## 这次出手打谁：瞄准锥内最近 > 全场最近。
func _aim_enemy() -> Node3D:
	var front := _nearest_enemy_in_arc(AIM_CONE_DEGREES, acquire_range)
	return front if front != null else _nearest_enemy()


## 净化咒：清掉自身负面状态、解除被偷/被寄生的法术、把附近的灵魂护法照出来 6 秒。
## 两分钟一次的说法在森林版里先收成 20 秒冷却（手感优先）。
func _purify() -> void:
	_purify_cd = 20.0
	Statuses.reset()
	SpellBook.clear_silence()
	for node in get_tree().get_nodes_in_group("soul_guardian"):
		if node.has_method("reveal_for"):
			node.reveal_for(6.0)
	var p: Node3D = get_parent() as Node3D
	if p != null:
		GuardianFx.shockwave(p.get_parent(), p.global_position, 6.0, Color(0.85, 0.75, 1.0))
		SkillFx.spawn(p.get_parent(), p.global_position, "purify")
