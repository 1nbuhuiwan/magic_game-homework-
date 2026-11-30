extends Node3D
## 第一关：森林。
##
## 主角在开阔地中央，怪从四周的森林里不断刷出来，**活满 2 分钟**；
## 时间到了小怪集体退场，BOSS「森林巨熊」登场。
##
## 阶段和剩余时间供 HUD 读取（挂在 level 组里）。

enum Phase { SURVIVE, BOSS, CLEARED, MYSTERY }

## 通关之后醒来的地方。
const ROOM_SCENE := "res://scenes/town/room.tscn"

const SURVIVE_TIME := 120.0
## 空地面积相对第一版的倍数。
##
## **注意是按面积算的**：面积 = πr²，所以「大 8 倍」是半径 ×√8 ≈ 2.83，
## 不是半径 ×8（那会变成半径 112 米，镜头里只剩一片草）。
@export var arena_area_scale: float = 8.0
## 第一版的空地半径。现在的半径 = 这个 × √面积倍数。
@export var base_arena_radius: float = 14.0
const WALL_SEGMENTS := 30

## 下面两个在 _ready 里按上面两个算出来
var arena_radius: float = 14.0
## 刷怪圈。留在空地里面一点，别贴着石头刷出来。
var spawn_radius: float = 10.5

## 刷怪间隔。空地大了之后按原来的节奏会显得空，所以整体收紧了。
@export var spawn_interval_start: float = 2.2
@export var spawn_interval_end: float = 0.7
## 场上同时最多几只。空地大了 8 倍，但怪不能也翻 8 倍 ——
## 那是 272 只，性能和画面都受不了。这里取个折中。
@export var max_enemies: int = 80
## 难度上限。撑到最后一刻时，小怪的血量和伤害是这个倍数。
## 1.0 = 全程一样难，1.9 = 最后比开场强 90%。设成 1.0 就关掉强度成长。
@export var difficulty_power_max: float = 0.9
@export var boss_scene: PackedScene
## 通关之后冒出来的那个「？？？」。
@export var mystery_scene: PackedScene

var phase: int = Phase.SURVIVE
var time_left: float = SURVIVE_TIME
## 0~1 的难度进度。跟着倒计时走，会写进存档。
var difficulty: float = 0.0

var _spawn_timer: float = 2.0
var _scenes: Array[PackedScene] = []
var _elements: Array[int] = []
## 正在读存档的时候不要再自动存一次，免得把存档写脏。
var _restoring: bool = false

@onready var enemies: Node3D = $Enemies


func _ready() -> void:
	add_to_group("level")
	arena_radius = base_arena_radius * sqrt(arena_area_scale)
	spawn_radius = arena_radius * 0.75
	print("[第一关] 空地半径 %.1f 米（面积 ×%.1f），刷怪圈 %.1f，同时最多 %d 只"
		% [arena_radius, arena_area_scale, spawn_radius, max_enemies])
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
	# 从维度界面点"继续游戏"进来的话，存档在场景装好之后才应用。
	if SaveSystem.consume_pending_load():
		_load_save_after_ready()


func _load_save_after_ready() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	SaveSystem.load_game(SaveSystem.pending_slot())


## 存档用：打到哪个阶段、还剩多少秒、难度多少、场上还有哪些怪。
func to_dict() -> Dictionary:
	return {
		"phase": phase,
		"time_left": time_left,
		"difficulty": difficulty,
		"enemies": _collect_enemies(),
	}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	var saved_phase := int(data.get("phase", Phase.SURVIVE))
	time_left = clampf(float(data.get("time_left", SURVIVE_TIME)), 0.0, SURVIVE_TIME)
	# 难度正常是跟着倒计时推出来的；存档里记一份，是为了以后改了曲线
	# 也不会把老存档的强度解读错。
	difficulty = clampf(
			float(data.get("difficulty", 1.0 - time_left / SURVIVE_TIME)), 0.0, 1.0)
	_clear_enemies()
	_restore_enemies(data.get("enemies", []))
	if saved_phase == Phase.BOSS:
		phase = Phase.BOSS
		time_left = 0.0
		_restoring = true
		# 存档里带着 BOSS 就原样接上（血量也接着算）；
		# 老存档没这个字段，那就补一个满血的出来。
		if get_tree().get_first_node_in_group("boss") == null:
			_spawn_boss()
		_restoring = false
	elif saved_phase == Phase.CLEARED:
		phase = Phase.CLEARED
		time_left = 0.0
	else:
		phase = Phase.SURVIVE


## 把场上的怪整个打包：种类、位置、血量、属性、强度。
## 不存这一份的话，读档回来就是一片空场，要等三十多秒才重新攒起来。
func _collect_enemies() -> Array:
	var list: Array = []
	for child in enemies.get_children():
		if not (child is Node3D) or child.is_queued_for_deletion():
			continue
		# 只存真正参战的怪。「？？？」不在 enemy 组里，别把它存进去。
		if not child.is_in_group("enemy"):
			continue
		# 正在退场的（BOSS 登场时那一批）不算数，读档时不该把它们叫回来。
		if child.get("_retreating") == true:
			continue
		var pos := (child as Node3D).global_position
		var entry := {
			"scene": child.scene_file_path,
			"pos": [pos.x, pos.y, pos.z],
		}
		if "health" in child:
			entry["health"] = child.health
		if "element" in child:
			entry["element"] = int(child.element)
		if "power_scale" in child:
			entry["power_scale"] = float(child.power_scale)
		list.append(entry)
	return list


func _clear_enemies() -> void:
	for child in enemies.get_children():
		# 先摘下来再 free：不然这一帧里新旧怪会混在一起数。
		enemies.remove_child(child)
		child.queue_free()


func _restore_enemies(list: Variant) -> void:
	if not (list is Array):
		return
	for raw in (list as Array):
		if not (raw is Dictionary):
			continue
		var entry: Dictionary = raw
		var path := str(entry.get("scene", ""))
		if path.is_empty() or not ResourceLoader.exists(path):
			continue
		var packed: PackedScene = load(path)
		if packed == null:
			continue
		var node := packed.instantiate()
		# 同样：属性、强度要在 add_child 之前设好。
		if "element" in node:
			node.element = int(entry.get("element", Elements.Kind.NONE))
		if "power_scale" in node:
			node.power_scale = float(entry.get("power_scale", 1.0))
		enemies.add_child(node)
		if node is Node3D:
			var pos: Variant = entry.get("pos", null)
			if pos is Array and (pos as Array).size() == 3:
				# y 夹到 0 以上：存档正好落在跳起来的瞬间也不会卡在半空
				(node as Node3D).global_position = Vector3(
						float(pos[0]), maxf(0.0, float(pos[1])), float(pos[2]))
		if "health" in node:
			node.health = clampf(float(entry.get("health", node.max_health)),
					1.0, node.max_health)


## 沿竞技场边缘摆一圈不可见的碰撞墙。
## 树和石头本身有碰撞，但中间有缝，光靠它们拦不住；这圈墙是兜底。
func _build_boundary() -> void:
	var body := StaticBody3D.new()
	body.name = "Boundary"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	# 每段稍微加长一点，相邻两段能咬合，不会漏出缝
	var seg_len := TAU * arena_radius / float(WALL_SEGMENTS) * 1.25
	for i in WALL_SEGMENTS:
		var a := TAU * float(i) / float(WALL_SEGMENTS)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(seg_len, 3.0, 0.6)
		shape.shape = box
		# 盒子长边要贴着圆的切线，绕 Y 转 -(a + 90°)
		shape.transform = Transform3D(
				Basis(Vector3.UP, -(a + PI * 0.5)),
				Vector3(cos(a) * arena_radius, 1.5, sin(a) * arena_radius))
		body.add_child(shape)


func _process(delta: float) -> void:
	if phase != Phase.SURVIVE:
		return
	time_left = maxf(0.0, time_left - delta)
	_spawn_timer -= delta
	# 越到后面刷得越密
	var progress := 1.0 - time_left / SURVIVE_TIME
	difficulty = clampf(progress, 0.0, 1.0)
	if _spawn_timer <= 0.0 and _alive_count() < max_enemies:
		_spawn_timer = lerpf(spawn_interval_start, spawn_interval_end, progress)
		_spawn()
	if time_left <= 0.0:
		_start_boss()


## 当前这波怪的强度倍率，交给 EnemyBase.power_scale。
func power_scale() -> float:
	return 1.0 + difficulty_power_max * difficulty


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
	# 属性、强度都得在 add_child **之前**设：
	# _ready 里要拿它们算血量上限、给精灵上色，晚了就全白做。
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


func _start_boss() -> void:
	phase = Phase.BOSS
	difficulty = 1.0
	# 小怪退场
	for e in enemies.get_children():
		if e.has_method("retreat"):
			e.retreat()
	EventBus.camera_shake_requested.emit(0.8, 0.5)
	# 留一拍再放 BOSS，别和退场挤在一起。
	# 第二个参数 false = 暂停时这个计时器也停，不然暂停里 BOSS 会偷偷登场。
	await get_tree().create_timer(2.2, false).timeout
	# 这 2.2 秒里玩家可能已经退出了关卡（暂停里回维度界面 / 退出）。
	# 不检查的话，协程会在一个已经释放的节点上继续跑。
	if not is_inside_tree():
		return
	_spawn_boss()


func _spawn_boss() -> void:
	if boss_scene == null:
		return
	var boss := boss_scene.instantiate()
	enemies.add_child(boss)
	if boss is Node3D:
		(boss as Node3D).global_position = Vector3(arena_radius * 0.55, 0.0, 0.0)
	EventBus.camera_shake_requested.emit(1.2, 0.8)
	# BOSS 落地才存检查点：这时候小怪已经退场干净了，
	# 存档里就只有一只 BOSS，而不是一堆正在淡出的杂兵。
	if not _restoring:
		SaveSystem.save_game()


## BOSS 倒下 = 第一关通关。
func _on_enemy_died(enemy: Node3D, _at: Vector3) -> void:
	if phase != Phase.BOSS:
		return
	if enemy == null or not enemy.is_in_group("boss"):
		return
	phase = Phase.CLEARED
	EventBus.camera_shake_requested.emit(0.6, 0.5)
	_play_aftermath()


## 通关过场：熊倒下 → 「？？？」现身 → 把主角打晕 → 黑屏 → 醒在屋里。
##
## 全程把 unconcious 打开，所以玩家不会在这段里被打死 ——
## 这段是剧情，不是战斗，绝不能滑进死亡结算。
func _play_aftermath() -> void:
	await _wait(1.2)
	if _aborted():
		return
	phase = Phase.MYSTERY
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if mystery_scene == null or player == null:
		return
	var ghost: Node3D = mystery_scene.instantiate()
	enemies.add_child(ghost)
	ghost.global_position = player.global_position + Vector3(3.4, 0.0, -2.6)
	EventBus.camera_shake_requested.emit(1.1, 0.7)
	# 从这一刻起玩家已经动不了了，也打不动
	GameState.unconscious = true

	await _wait(2.1)
	if _aborted():
		return
	ghost.play_knockout()
	EventBus.camera_shake_requested.emit(1.6, 0.9)

	await _wait(1.1)
	if _aborted():
		return
	await SceneRouter.fade_to_black(1.5)
	await _wait(0.8)
	SceneRouter.go_to(ROOM_SCENE, 0.0)


## 暂停时不该继续推进剧情，所以计时器一律 process_always = false。
func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


## 玩家可能中途退出这一关（暂停里回维度界面），协程要自己停。
func _aborted() -> bool:
	return not is_inside_tree()
