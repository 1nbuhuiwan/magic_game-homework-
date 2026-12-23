extends "res://scripts/world/dimension_level.gd"
## 沙漠关卡：旧地图 + 3 分钟 + 每 30 秒一个机器人精英 + 最后登场的大 BOSS「铁骸巨像」。
##
## 流程（2026-12-20 用户定）：
##   0:00 ~ 3:00   存活：普通小怪照旧刷；第 30/60/90/120/150 秒各出一个机器人精英
##  3:00           小怪和还没打死的精英全部退场，BOSS 登场（phase = BOSS）
##   打死 BOSS      清空：标记通关、场地中央放圣殿入口（phase = CLEARED）
## 地图、主角机制都不动：场景是 dimension_level.tscn 的旧沙漠场（沙地 + 仙人掌），
## 主角是骷髅人原版机制（骨刀 / 骨密度 / 骨龄 / 重生）。
##
## 精英的四套「杀法」在各自的脚本里（robot_shield / robot_cannon / robot_blade / robot_bomb）；
## 这里只管：什么时候出、出哪一只、BOSS 什么时候来、打死 BOSS 后怎么收尾。

const ELITE_SCENES: Array[PackedScene] = [
	preload("res://scenes/enemies/robot_shield.tscn"),
	preload("res://scenes/enemies/robot_cannon.tscn"),
	preload("res://scenes/enemies/robot_blade.tscn"),
	preload("res://scenes/enemies/robot_bomb.tscn"),
]
const BOSS_SCENE: PackedScene = preload("res://scenes/enemies/boss_robot.tscn")

## 关卡时长：3 分钟
const DESERT_TIME := 180.0
## 每半分钟一个精英
const ELITE_INTERVAL := 30.0
## 第 30/60/90/120/150 秒各来一只（第 5 只同时是第 1 种强化版）
const ELITE_COUNT := 5
## 精英强度（2026-12-23 调低一点难度）：第一只 0.85 起，每只 +10% → 0.85 / 0.95 / 1.05 / 1.15 / 1.25
## （原来 1.0 起、每只 +15% → 1.0 ~ 1.6）
const ELITE_BASE_SCALE := 0.85
const ELITE_SCALE_STEP := 0.10

## 当前在场的精英（按出场顺序；死掉的留在数组里，由 current_elite() 过滤）
var elites: Array[Node3D] = []
var _elite_timer: float = ELITE_INTERVAL
var _elite_index: int = 0
var _boss: Node3D = null
var _boss_spawned: bool = false


func _ready() -> void:
	survive_time = DESERT_TIME
	time_left = DESERT_TIME
	# 2026-12-23 调低一点沙漠难度：小怪更稀、强度上限更低（原来是 2.2s→0.8s、上限 60、难度强度 ×1.9）
	spawn_interval_start = 2.6
	spawn_interval_end = 1.0
	max_enemies = 45
	difficulty_power_max = 0.65
	super()
	EventBus.enemy_died.connect(_on_enemy_died)
	print("[沙漠] %s：3 分钟内每 %.0f 秒来一只机器人精英（共 %d 只），之后是 BOSS"
		% [str(Dimensions.current().get("name", "?")), ELITE_INTERVAL, ELITE_COUNT])


# ── 每帧：刷怪 + 精英计时 + 到点叫 BOSS ───────────────────────────────


func _process(delta: float) -> void:
	if phase != Phase.SURVIVE:
		return
	time_left = maxf(0.0, time_left - delta)
	_spawn_timer -= delta
	var progress := 1.0 - time_left / survive_time
	difficulty = clampf(progress, 0.0, 1.0)
	if _spawn_timer <= 0.0 and _alive_count() < max_enemies:
		_spawn_timer = lerpf(spawn_interval_start, spawn_interval_end, progress)
		_spawn()
	# 精英：30 / 60 / 90 / 120 / 150 秒各一只
	if _elite_index < ELITE_COUNT:
		_elite_timer -= delta
		if _elite_timer <= 0.0:
			_elite_timer += ELITE_INTERVAL
			_spawn_elite()
	if time_left <= 0.0:
		_begin_boss()


func _alive_count() -> int:
	return enemies.get_child_count()


# ── 机器人精英 ─────────────────────────────────────────────────────────


func _spawn_elite() -> void:
	var scene: PackedScene = ELITE_SCENES[_elite_index % ELITE_SCENES.size()]
	var node := scene.instantiate() as Node3D
	if node == null:
		return
	# 强度在 add_child 之前设（EnemyBase._ready 里拿它算血量上限）
	if "power_scale" in node:
		node.set("power_scale", ELITE_BASE_SCALE + ELITE_SCALE_STEP * _elite_index)
	node.position = _elite_spawn_point()
	enemies.add_child(node)
	elites.append(node)
	_elite_index += 1
	EventBus.camera_shake_requested.emit(0.28, 0.22)


## 精英落在场内、离玩家至少 9 米（不能贴脸出来），优先选离玩家远的半圈。
func _elite_spawn_point() -> Vector3:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	for attempt in 16:
		var a := randf() * TAU
		var r := arena_radius * randf_range(0.5, 0.85)
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r)
		if player == null or p.distance_to(player.global_position) >= 9.0:
			return p
	return Vector3.ZERO


## 还活着的精英（给 HUD 的「精英 · 名字」和测试用）。
func current_elite() -> Node3D:
	for e in elites:
		if e != null and is_instance_valid(e) and e.is_inside_tree() and not e.is_dead():
			return e
	return null


# ── BOSS ───────────────────────────────────────────────────────────────


func _begin_boss() -> void:
	phase = Phase.BOSS
	time_left = 0.0
	# 小怪 + 还没打死的精英全部退场，给 BOSS 腾出干净的场地
	for e in enemies.get_children():
		if e.has_method("retreat"):
			e.retreat()
	elites.clear()
	_spawn_boss()
	EventBus.camera_shake_requested.emit(0.6, 0.5)
	if not _restoring:
		SaveSystem.save_game()


func _spawn_boss() -> void:
	if _boss != null and is_instance_valid(_boss):
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var pos := Vector3.ZERO
	if player != null:
		var a := randf() * TAU
		var r := minf(arena_radius * 0.45, 15.0)
		pos = Vector3(cos(a) * r, 0.0, sin(a) * r)
	_boss = BOSS_SCENE.instantiate() as Node3D
	if _boss == null:
		return
	_boss.position = pos
	_boss_spawned = true
	enemies.add_child(_boss)


func current_boss() -> Node3D:
	if _boss != null and is_instance_valid(_boss) and _boss.is_inside_tree() \
			and _boss.has_method("is_dead") and not _boss.is_dead():
		return _boss
	return null


func _on_enemy_died(node: Node, _pos: Vector3) -> void:
	if node == _boss:
		_on_boss_defeated()


func _on_boss_defeated() -> void:
	if phase == Phase.CLEARED:
		return
	phase = Phase.CLEARED
	EventBus.camera_shake_requested.emit(0.5, 0.4)
	TempleProgress.mark_cleared(Dimensions.current_id)
	if get_node_or_null("TempleGate") == null:
		_spawn_temple_gate()
	if not _restoring:
		SaveSystem.save_game()


# ── 存档 ───────────────────────────────────────────────────────────────


func to_dict() -> Dictionary:
	var d := super.to_dict()
	d["elite_index"] = _elite_index
	d["elite_timer"] = _elite_timer
	if _boss != null and is_instance_valid(_boss):
		d["boss_health"] = float(_boss.health)
	return d


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	super.from_dict(data)
	_elite_index = clampi(int(data.get("elite_index", 0)), 0, ELITE_COUNT)
	_elite_timer = clampf(float(data.get("elite_timer", ELITE_INTERVAL)), 0.0, ELITE_INTERVAL)
	# BOSS 阶段读档：BOSS 当场不存节点，重新放一只，血量回到存档值
	if phase == Phase.BOSS and (_boss == null or not is_instance_valid(_boss)):
		_spawn_boss()
		if _boss != null:
			var hp := float(data.get("boss_health", _boss.max_health))
			_boss.set("health", clampf(hp, 1.0, _boss.max_health))
