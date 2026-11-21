extends Node3D
## 新森林关卡：替代旧的 2 分钟竞技场。
## 按《森林.docx》的俯视图重排：左右两片森林，中间竖向水道 + 两座横桥；
## 左侧（西南）出生，顶部两处红色护法者祭坛 + 圣殿门。
## 玩家是 Sylwen；四个元素微精灵殿堂；旧竞技场 main.tscn 保留作教学。

const HALL_POSITIONS := [
	Vector3(-42, 0, 24),
	Vector3(-42, 0, -24),
	Vector3(42, 0, 24),
	Vector3(42, 0, -24),
]
const GUARDIAN_POSITIONS := [
	Vector3(-26, 0, 56),
	Vector3(26, 0, 56),
]
const PLAYER_START := Vector3(-48, 0, -12)
const HALL_SCRIPT := preload("res://scripts/world/micro_spirit_hall.gd")
const GATE_SCRIPT := preload("res://scripts/world/temple_gate.gd")
const GUARDIAN_SCRIPT := preload("res://scripts/world/guardian_shrine.gd")
const HIDDEN_SCRIPT := preload("res://scripts/world/hidden_cache.gd")

@onready var enemies: Node3D = $Enemies

var phase: int = 0
var time_left: float = 0.0
var difficulty: float = 0.0


func is_new_forest() -> bool:
	return true


func _ready() -> void:
	add_to_group("level")
	_build_boundary()
	_build_river_and_bridges()
	_place_player()
	_build_halls()
	_build_guardians()
	_build_hidden_cache()
	_build_temple_gate()
	_spawn_enemies()


## 中间一条竖向河；两座横桥在 z=±14，桥外河面挡住玩家。
func _build_river_and_bridges() -> void:
	var water := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(8, 0.12, 120)
	water.mesh = wm
	water.position = Vector3(0, -0.04, 0)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.12, 0.38, 0.55)
	wmat.emission_enabled = true
	wmat.emission = Color(0.05, 0.18, 0.28)
	wmat.emission_energy_multiplier = 0.35
	water.material_override = wmat
	add_child(water)
	# 河面三段挡墙，留出 z≈[-8,8] 和 z≈[-20,-8] / [8,20] 的桥口。
	for seg in [
		{"z": 40.0, "len": 40.0},
		{"z": 0.0, "len": 16.0},
		{"z": -40.0, "len": 40.0},
	]:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(8, 2.0, float(seg["len"]))
		shape.shape = box
		body.add_child(shape)
		body.position = Vector3(0, 1.0, float(seg["z"]))
		add_child(body)
	for z in [-14.0, 14.0]:
		var bridge := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(12, 0.18, 8)
		bridge.mesh = bm
		bridge.position = Vector3(0, 0.06, z)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.42, 0.28, 0.16)
		bridge.material_override = bmat
		add_child(bridge)


func _place_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		player.global_position = PLAYER_START


func _build_boundary() -> void:
	for i in 4:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(140, 8, 2)
		shape.shape = box
		body.add_child(shape)
		var spots := [Vector3(0, 0, 70), Vector3(0, 0, -70),
				Vector3(70, 0, 0), Vector3(-70, 0, 0)]
		body.position = spots[i]
		if i >= 2:
			body.rotation.y = PI * 0.5
		add_child(body)


func _build_halls() -> void:
	for i in mini(HALL_POSITIONS.size(), Mage.all.size()):
		var hall := Area3D.new()
		hall.set_script(HALL_SCRIPT)
		hall.set("element_index", i)
		hall.position = HALL_POSITIONS[i]
		add_child(hall)


## 图顶部两处红色结构：护法者祭坛（本阶段可查看/触发提示）。
func _build_guardians() -> void:
	for i in GUARDIAN_POSITIONS.size():
		var shrine := Area3D.new()
		shrine.set_script(GUARDIAN_SCRIPT)
		shrine.set("guardian_name", "森林护法者 %d" % (i + 1))
		shrine.position = GUARDIAN_POSITIONS[i]
		add_child(shrine)


func _build_hidden_cache() -> void:
	var cache := Area3D.new()
	cache.set_script(HIDDEN_SCRIPT)
	cache.position = Vector3(-56, 0, 38)
	add_child(cache)


func _build_temple_gate() -> void:
	var gate := Area3D.new()
	gate.set_script(GATE_SCRIPT)
	gate.set("source_dimension", "forest")
	gate.position = Vector3(0, 0, 64)
	add_child(gate)


func _spawn_enemies() -> void:
	var scenes := [
		load("res://scenes/enemies/slime.tscn"),
		load("res://scenes/enemies/goblin.tscn"),
		load("res://scenes/enemies/beast.tscn"),
	]
	var spots := [
		Vector3(-18, 0, -30), Vector3(18, 0, -30),
		Vector3(-18, 0, 30), Vector3(18, 0, 30),
		Vector3(-44, 0, 0), Vector3(44, 0, 0),
	]
	for i in spots.size():
		var enemy: Node3D = scenes[i % scenes.size()].instantiate() as Node3D
		enemy.position = spots[i]
		enemies.add_child(enemy)
