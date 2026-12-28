extends Node3D
## 维度关卡（森林 / 沙漠 / 海洋以外的那几个）。
##
## 玩法：活满 SURVIVE_TIME 秒，怪一直从四周刷；第 30/60/90 秒各来一只机器人精英，
## 时间到后小怪和精英退场、BOSS「铁骸巨像」登场；**打死 BOSS 才清空**，
## 清空后场地中央放圣殿入口（可回选关或进圣殿）。
##
## 沙漠（desert_level.gd）继承本脚本，只把时长/精英数量/强度换成它自己的配置。
## 世界（地面/天空/阳光/边界摆件）由根节点上的 dimension_world.gd 现搭，
## 这里只管刷怪、精英/BOSS 流程和阶段。阶段号和 level.gd 保持一致，HUD 才能共用。

enum Phase { SURVIVE, BOSS, CLEARED, MYSTERY }

const SURVIVE_TIME := 120.0
const ARENA_AREA_SCALE := 8.0
const BASE_RADIUS := 14.0
const WALL_SEGMENTS := 30

## 复用的沙漠机器人精英/BOSS 场景与节奏（30 秒一只）。
const ELITE_SCENES: Array[PackedScene] = [
	preload("res://scenes/enemies/robot_shield.tscn"),
	preload("res://scenes/enemies/robot_cannon.tscn"),
	preload("res://scenes/enemies/robot_blade.tscn"),
	preload("res://scenes/enemies/robot_bomb.tscn"),
]
const BOSS_SCENE: PackedScene = preload("res://scenes/enemies/boss_robot.tscn")
const ELITE_INTERVAL := 30.0
## 污地 / 火山 / 冰川的机器人立绘变体：只换贴图目录，AI / 数值 / 招式保持原样。
const ROBOT_VARIANT_DIMENSIONS := ["swamp", "volcano", "glacier"]
const ROBOT_VARIANT_MONSTERS := ["robot_shield", "robot_cannon", "robot_blade", "boss_robot"]

@export var spawn_interval_start: float = 2.6
@export var spawn_interval_end: float = 1.0
@export var max_enemies: int = 45
@export var difficulty_power_max: float = 0.65

var phase: int = Phase.SURVIVE
## 关卡时长。污地/火山/冰川 2 分钟，沙漠 3 分钟（在 desert_level.gd 里覆盖）。
var survive_time: float = SURVIVE_TIME
var time_left: float = SURVIVE_TIME
var difficulty: float = 0.0
var arena_radius: float = BASE_RADIUS
var spawn_radius: float = 10.5

## 精英/BOSS 配置：默认给污地/火山/冰川的临时版（3 只、强度更低、BOSS 更脆）。
var elite_count: int = 3
var elite_base_scale: float = 0.65
var elite_scale_step: float = 0.10
var boss_power_scale: float = 0.60

## 当前在场的精英（按出场顺序；死掉的留在数组里，由 current_elite() 过滤）
var elites: Array[Node3D] = []
var _elite_timer: float = ELITE_INTERVAL
var _elite_index: int = 0
var _boss: Node3D = null
var _boss_spawned: bool = false


func minimap_bounds() -> Rect2:
	return Rect2(Vector2(-arena_radius, -arena_radius), Vector2(arena_radius * 2.0, arena_radius * 2.0))

var _spawn_timer: float = 2.0
var _scenes: Array[PackedScene] = []
var _elements: Array[int] = []
var _restoring := false

@onready var enemies: Node3D = $Enemies


func _ready() -> void:
	add_to_group("level")
	# 从任何路径进这个关卡（选维度 / 死亡重开 / 读档 / 直接跑场景）都要认对主角：
	# 维度菜单那次 setup 只覆盖"从菜单进"的路径，死亡重开不会经过菜单。
	var hero_id := Dimensions.hero_sprite(Dimensions.current_id)
	if hero_id != "":
		Mage.set_hero(Dimensions.hero_mage(Dimensions.current_id))
		HeroStats.setup(hero_id)

	arena_radius = BASE_RADIUS * sqrt(ARENA_AREA_SCALE)
	spawn_radius = arena_radius * 0.75
	_scenes = [
		load("res://scenes/enemies/slime.tscn"),
		load("res://scenes/enemies/beast.tscn"),
		load("res://scenes/enemies/goblin.tscn"),
	]
	# 维度专属的怪：写在维度表的 theme.scenes 里（例如海洋的喷酸怪）
	for path in Dimensions.theme().get("scenes", []):
		_scenes.append(load(str(path)))
	# 这个维度刷什么属性的怪，写在维度表的 theme.enemies 里
	for kind in Dimensions.theme().get("enemies", []):
		_elements.append(int(kind))
	if _elements.is_empty():
		_elements = [Elements.Kind.FIRE, Elements.Kind.WIND, Elements.Kind.ICE,
				Elements.Kind.WATER, Elements.Kind.DARK]
	_build_boundary()
	for e in enemies.get_children():
		e.queue_free()
	EventBus.enemy_died.connect(_on_enemy_died)
	print("[维度] %s：半径 %.1f，怪属性 %s"
		% [str(Dimensions.current().get("name", "?")), arena_radius, str(_elements)])
	if SaveSystem.consume_pending_load():
		_load_save_after_ready()


func _load_save_after_ready() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	SaveSystem.load_game(SaveSystem.pending_slot())


## 一圈碰撞墙，别让玩家走出空地。
func _build_boundary() -> void:
	var body := StaticBody3D.new()
	body.name = "Boundary"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var seg_len := TAU * arena_radius / float(WALL_SEGMENTS) * 1.25
	for i in WALL_SEGMENTS:
		var a := TAU * float(i) / float(WALL_SEGMENTS)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(seg_len, 3.0, 0.6)
		shape.shape = box
		shape.transform = Transform3D(
				Basis(Vector3.UP, -(a + PI * 0.5)),
				Vector3(cos(a) * arena_radius, 1.5, sin(a) * arena_radius))
		body.add_child(shape)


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
	# 精英：第 30 / 60 / 90 秒各一只（沙漠是 30~150 秒共 5 只）
	if _elite_index < elite_count:
		_elite_timer -= delta
		if _elite_timer <= 0.0:
			_elite_timer += ELITE_INTERVAL
			_spawn_elite()
	if time_left <= 0.0:
		_begin_boss()


func _alive_count() -> int:
	return enemies.get_child_count()


# ── 机器人精英（复用沙漠那套场景与杀法）─────────────────────────────────


func _spawn_elite() -> void:
	var scene: PackedScene = ELITE_SCENES[_elite_index % ELITE_SCENES.size()]
	var node := scene.instantiate() as Node3D
	if node == null:
		return
	# 强度在 add_child 之前设（EnemyBase._ready 里拿它算血量上限）
	if "power_scale" in node:
		node.set("power_scale", elite_base_scale + elite_scale_step * _elite_index)
	_apply_sprite_variant(node)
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
	_apply_sprite_variant(_boss)
	# 临时版三关更容易打：BOSS 出生前按倍率缩放血量/接触伤害，招式伤害也同比降低；沙漠用 1.0 保持原样。
	if "power_scale" in _boss:
		_boss.set("power_scale", boss_power_scale)
	if boss_power_scale < 1.0:
		for prop in ["slam_damage", "charge_damage", "barrage_damage"]:
			if prop in _boss:
				_boss.set(prop, float(_boss.get(prop)) * boss_power_scale)
	# 火山 / 冰川临时版：BOSS 无属性，避免火焰人 / 冰人被 0.5 抵抗；污地 / 沙漠仍为火。
	if Dimensions.current_id in ["volcano", "glacier"] and "element" in _boss:
		_boss.set("element", Elements.Kind.NONE)
	_boss.position = pos
	_boss_spawned = true
	enemies.add_child(_boss)


func current_boss() -> Node3D:
	if _boss != null and is_instance_valid(_boss) and _boss.is_inside_tree() \
			and _boss.has_method("is_dead") and not _boss.is_dead():
		return _boss
	return null


## 入树前给三关的机器人精英 / BOSS 换上对应维度的立绘目录（沙漠及其它场景不动）。
func _apply_sprite_variant(node: Node3D) -> void:
	if not Dimensions.current_id in ROBOT_VARIANT_DIMENSIONS:
		return
	if str(node.get("monster_id")) in ROBOT_VARIANT_MONSTERS:
		node.set("sprite_variant", Dimensions.current_id)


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


## 兼容旧调用：直接清空并放圣殿门（旧的基础版倒计时直接清空用；现在由击败 BOSS 触发）。
func _clear_arena() -> void:
	_on_boss_defeated()


## 清空后在场地中央放圣殿入口；玩家自己决定什么时候进去。
func _spawn_temple_gate() -> void:
	const GATE_SCRIPT := preload("res://scripts/world/temple_gate.gd")
	var gate := Area3D.new()
	gate.name = "TempleGate"
	gate.set_script(GATE_SCRIPT)
	gate.set("source_dimension", Dimensions.current_id)
	gate.position = Vector3(0, 0, 0)
	add_child(gate)


func power_scale() -> float:
	return 1.0 + difficulty_power_max * difficulty


func phase_name() -> String:
	match phase:
		Phase.BOSS:
			return "BOSS"
		Phase.CLEARED:
			return "清空"
	return "存活"


func _spawn() -> void:
	var scene: PackedScene = _scenes[randi() % _scenes.size()]
	var node := scene.instantiate()
	# 属性、强度都得在 add_child **之前**设（_ready 里要用）
	if "element" in node:
		node.element = _elements[randi() % _elements.size()]
	if "power_scale" in node:
		node.power_scale = power_scale()
	if "attack_windup" in node:
		node.attack_windup = 0.45
	enemies.add_child(node)
	var a := randf() * TAU
	var r := spawn_radius + randf_range(-arena_radius * 0.06, arena_radius * 0.06)
	if node is Node3D:
		(node as Node3D).global_position = Vector3(cos(a) * r, 0.0, sin(a) * r)


# ── 存档 ───────────────────────────────────────────────────────────────


func to_dict() -> Dictionary:
	var d := {"phase": phase, "time_left": time_left, "difficulty": difficulty,
			"elite_index": _elite_index, "elite_timer": _elite_timer}
	if _boss != null and is_instance_valid(_boss):
		d["boss_health"] = float(_boss.health)
	return d


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	_restoring = true
	phase = int(data.get("phase", Phase.SURVIVE))
	time_left = clampf(float(data.get("time_left", survive_time)), 0.0, survive_time)
	difficulty = clampf(float(data.get("difficulty", 0.0)), 0.0, 1.0)
	_elite_index = clampi(int(data.get("elite_index", 0)), 0, elite_count)
	_elite_timer = clampf(float(data.get("elite_timer", ELITE_INTERVAL)), 0.0, ELITE_INTERVAL)
	if phase == Phase.CLEARED:
		time_left = 0.0
		# CLEARED 存档：门是 _on_boss_defeated() 当场刷的，读档要补回来，
		# 否则读档后是"没怪也没门"的空场，永远进不了圣殿（审查 S5）。
		if get_node_or_null("TempleGate") == null:
			_spawn_temple_gate()
	elif phase == Phase.BOSS:
		time_left = 0.0
		# BOSS 阶段读档：BOSS 当场不存节点，重新放一只，血量回到存档值
		if _boss == null or not is_instance_valid(_boss):
			_spawn_boss()
		if _boss != null and is_instance_valid(_boss):
			var hp := float(data.get("boss_health", _boss.max_health))
			_boss.set("health", clampf(hp, 1.0, _boss.max_health))
	else:
		phase = Phase.SURVIVE
	_restoring = false
