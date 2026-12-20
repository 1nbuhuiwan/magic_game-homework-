extends Node3D
## 维度关卡（森林以外的那些）。
##
## 玩法是**最基础的一版**：活满 SURVIVE_TIME 秒，怪一直从四周刷；
## 时间到了小怪退场，这一维度就算清空。没有 BOSS、没有剧情过场 ——
## 那些等各自的维度内容做出来再单独加。
##
## 世界（地面/天空/阳光/边界摆件）由根节点上的 dimension_world.gd 现搭，
## 这里只管刷怪和阶段。阶段号和 level.gd 保持一致，HUD 才能共用。

enum Phase { SURVIVE, BOSS, CLEARED, MYSTERY }

const SURVIVE_TIME := 120.0
const ARENA_AREA_SCALE := 8.0
const BASE_RADIUS := 14.0
const WALL_SEGMENTS := 30

@export var spawn_interval_start: float = 2.2
@export var spawn_interval_end: float = 0.8
@export var max_enemies: int = 60
@export var difficulty_power_max: float = 0.9

var phase: int = Phase.SURVIVE
## 关卡时长。沙漠是 3 分钟，其它维度沿用 SURVIVE_TIME（2 分钟）。
var survive_time: float = SURVIVE_TIME
var time_left: float = SURVIVE_TIME
var difficulty: float = 0.0
var arena_radius: float = BASE_RADIUS
var spawn_radius: float = 10.5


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
	if time_left <= 0.0:
		_clear_arena()


## 时间到了：小怪退场，这一维度清空。
func _clear_arena() -> void:
	phase = Phase.CLEARED
	for e in enemies.get_children():
		if e.has_method("retreat"):
			e.retreat()
	EventBus.camera_shake_requested.emit(0.5, 0.4)
	TempleProgress.mark_cleared(Dimensions.current_id)
	_spawn_temple_gate()
	if not _restoring:
		SaveSystem.save_game()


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
	return "存活" if phase == Phase.SURVIVE else "清空"


func _alive_count() -> int:
	return enemies.get_child_count()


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
	return {"phase": phase, "time_left": time_left, "difficulty": difficulty}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	_restoring = true
	phase = int(data.get("phase", Phase.SURVIVE))
	time_left = clampf(float(data.get("time_left", survive_time)), 0.0, survive_time)
	difficulty = clampf(float(data.get("difficulty", 0.0)), 0.0, 1.0)
	# CLEARED 存档：门是 _clear_arena() 当场刷的，读档要补回来，
	# 否则读档后是"没怪也没门"的空场，永远进不了圣殿（审查 S5）。
	if phase == Phase.CLEARED and get_node_or_null("TempleGate") == null:
		_spawn_temple_gate()
	_restoring = false
