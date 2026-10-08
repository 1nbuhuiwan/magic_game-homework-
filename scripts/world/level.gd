extends Node3D
## 第一关：森林。
##
## 主角在开阔地中央，怪从四周的森林里不断刷出来，**活满 2 分钟**；
## 时间到了小怪集体退场，BOSS「森林巨熊」登场。
##
## 阶段和剩余时间供 HUD 读取（挂在 level 组里）。

enum Phase { SURVIVE, BOSS, CLEARED }

const SURVIVE_TIME := 120.0
## 刷怪圈半径。再往外是岩石（12.7 起，带碰撞）和树（13.7 起），
## 卡在这以内刷，才不会有怪直接卡在石头里。
const SPAWN_RADIUS := 10.5
## 竞技场边界。玩家和怪都不能跑出森林，免得跑进没有内容的空地。
const ARENA_RADIUS := 14.0
const WALL_SEGMENTS := 30

@export var spawn_interval_start: float = 3.0
@export var spawn_interval_end: float = 0.9
@export var max_enemies: int = 34
@export var boss_scene: PackedScene

var phase: int = Phase.SURVIVE
var time_left: float = SURVIVE_TIME

var _spawn_timer: float = 2.0
var _scenes: Array[PackedScene] = []
var _elements: Array[int] = []
## 正在读存档的时候不要再自动存一次，免得把存档写脏。
var _restoring: bool = false

@onready var enemies: Node3D = $Enemies


func _ready() -> void:
	add_to_group("level")
	_scenes = [
		load("res://scenes/enemies/slime.tscn"),
		load("res://scenes/enemies/beast.tscn"),
		load("res://scenes/enemies/goblin.tscn"),
	]
	_build_boundary()
	_elements = [Elements.Kind.FIRE, Elements.Kind.WIND, Elements.Kind.ICE,
			Elements.Kind.WATER, Elements.Kind.DARK]
	# 场景里预摆的怪清掉，改成全部由这里生成
	for e in enemies.get_children():
		e.queue_free()
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.get_parent() != enemies:
			e.queue_free()
	EventBus.enemy_died.connect(_on_enemy_died)
	# 从主菜单点"继续游戏"进来的话，存档在场景装好之后才应用。
	if SaveSystem.consume_pending_load():
		_load_save_after_ready()


func _load_save_after_ready() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	SaveSystem.load_game(SaveSystem.pending_slot())


## 存档用：存档时打到哪个阶段、还剩多少秒。
func to_dict() -> Dictionary:
	return {
		"phase": phase,
		"time_left": time_left,
	}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	var saved_phase := int(data.get("phase", Phase.SURVIVE))
	time_left = clampf(float(data.get("time_left", SURVIVE_TIME)), 0.0, SURVIVE_TIME)
	if saved_phase == Phase.BOSS:
		# 存档点就在 BOSS 战：直接重开这场 BOSS，不重复倒计时。
		time_left = 0.0
		_restoring = true
		_start_boss()
		_restoring = false
	elif saved_phase == Phase.CLEARED:
		phase = Phase.CLEARED
		time_left = 0.0


## 沿竞技场边缘摆一圈不可见的碰撞墙。
## 树和石头本身有碰撞，但中间有缝，光靠它们拦不住；这圈墙是兜底。
func _build_boundary() -> void:
	var body := StaticBody3D.new()
	body.name = "Boundary"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	# 每段稍微加长一点，相邻两段能咬合，不会漏出缝
	var seg_len := TAU * ARENA_RADIUS / float(WALL_SEGMENTS) * 1.25
	for i in WALL_SEGMENTS:
		var a := TAU * float(i) / float(WALL_SEGMENTS)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(seg_len, 3.0, 0.6)
		shape.shape = box
		# 盒子长边要贴着圆的切线，绕 Y 转 -(a + 90°)
		shape.transform = Transform3D(
				Basis(Vector3.UP, -(a + PI * 0.5)),
				Vector3(cos(a) * ARENA_RADIUS, 1.5, sin(a) * ARENA_RADIUS))
		body.add_child(shape)


func _process(delta: float) -> void:
	if phase != Phase.SURVIVE:
		return
	time_left = maxf(0.0, time_left - delta)
	_spawn_timer -= delta
	# 越到后面刷得越密
	var progress := 1.0 - time_left / SURVIVE_TIME
	if _spawn_timer <= 0.0 and _alive_count() < max_enemies:
		_spawn_timer = lerpf(spawn_interval_start, spawn_interval_end, progress)
		_spawn()
	if time_left <= 0.0:
		_start_boss()


func phase_name() -> String:
	match phase:
		Phase.SURVIVE:
			return "存活"
		Phase.BOSS:
			return "BOSS"
	return "通关"


func _alive_count() -> int:
	return enemies.get_child_count()


func _spawn() -> void:
	var scene := _scenes[randi() % _scenes.size()]
	var node := scene.instantiate()
	enemies.add_child(node)
	var a := randf() * TAU
	var r := SPAWN_RADIUS + randf_range(-1.2, 1.2)
	if node is Node3D:
		(node as Node3D).global_position = Vector3(cos(a) * r, 0.0, sin(a) * r)
	# 随机属性，逼玩家在相克上做取舍
	if "element" in node:
		node.element = _elements[randi() % _elements.size()]
	if "attack_windup" in node:
		node.attack_windup = 0.45


func _start_boss() -> void:
	phase = Phase.BOSS
	# 小怪退场
	for e in enemies.get_children():
		if e.has_method("retreat"):
			e.retreat()
	EventBus.camera_shake_requested.emit(0.8, 0.5)
	# 进 BOSS 战自动存一次档，这就是这一关的检查点。
	if not _restoring:
		SaveSystem.save_game()
	# 留一拍再放 BOSS，别和退场挤在一起。
	# 第二个参数 false = 暂停时这个计时器也停，不然暂停里 BOSS 会偷偷登场。
	await get_tree().create_timer(2.2, false).timeout
	# 这 2.2 秒里玩家可能已经退出了关卡（暂停里回主菜单 / 退出）。
	# 不检查的话，协程会在一个已经释放的节点上继续跑。
	if not is_inside_tree():
		return
	if boss_scene == null:
		return
	var boss := boss_scene.instantiate()
	enemies.add_child(boss)
	if boss is Node3D:
		(boss as Node3D).global_position = Vector3(SPAWN_RADIUS * 0.7, 0.0, 0.0)
	EventBus.camera_shake_requested.emit(1.2, 0.8)


## BOSS 倒下 = 第一关通关。
func _on_enemy_died(enemy: Node3D, _at: Vector3) -> void:
	if phase != Phase.BOSS:
		return
	if enemy == null or not enemy.is_in_group("boss"):
		return
	phase = Phase.CLEARED
	EventBus.camera_shake_requested.emit(0.6, 0.5)
