extends Node3D
## 新森林关卡：替代旧的 2 分钟竞技场。
## 玩家是 Sylwen；四个元素微精灵殿堂；顶部圣殿入口；少量敌人供试 K/J。
## 旧竞技场 main.tscn 保留，作为日后的教学关。

const HALL_POSITIONS := [
	Vector3(30, 0, 20),
	Vector3(-30, 0, 20),
	Vector3(30, 0, -20),
	Vector3(-30, 0, -20),
]
const HALL_SCRIPT := preload("res://scripts/world/micro_spirit_hall.gd")
const GATE_SCRIPT := preload("res://scripts/world/temple_gate.gd")

@onready var enemies: Node3D = $Enemies

## HUD/暂停仍读这几个字段；新森林没有计时和 BOSS。
var phase: int = 0
var time_left: float = 0.0
var difficulty: float = 0.0


func is_new_forest() -> bool:
	return true


func _ready() -> void:
	add_to_group("level")
	_build_boundary()
	_build_river_bridge()
	_place_player()
	_build_halls()
	_build_temple_gate()
	_spawn_enemies()


## 两片森林中间一条河 + 一座魔法桥；河面挡住玩家，只能走桥。
func _build_river_bridge() -> void:
	var water := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(130, 0.12, 6)
	water.mesh = wm
	water.position = Vector3(0, -0.04, 0)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.12, 0.38, 0.55)
	wmat.emission_enabled = true
	wmat.emission = Color(0.05, 0.18, 0.28)
	wmat.emission_energy_multiplier = 0.35
	water.material_override = wmat
	add_child(water)
	# 河面两侧挡墙，中间 x∈[-4,4] 留给桥。
	for side in [-1, 1]:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(61, 2.0, 6)
		shape.shape = box
		body.add_child(shape)
		body.position = Vector3(side * 34.5, 1.0, 0)
		add_child(body)
	var bridge := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(8, 0.18, 10)
	bridge.mesh = bm
	bridge.position = Vector3(0, 0.06, 0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.42, 0.28, 0.16)
	bridge.material_override = bmat
	add_child(bridge)


func _place_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		player.global_position = Vector3(0, 0, -42)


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


func _build_temple_gate() -> void:
	var gate := Area3D.new()
	gate.set_script(GATE_SCRIPT)
	gate.set("source_dimension", "forest")
	gate.position = Vector3(0, 0, 55)
	add_child(gate)


func _spawn_enemies() -> void:
	var scenes := [
		load("res://scenes/enemies/slime.tscn"),
		load("res://scenes/enemies/goblin.tscn"),
		load("res://scenes/enemies/beast.tscn"),
	]
	var spots := [
		Vector3(10, 0, 12), Vector3(-12, 0, 10), Vector3(8, 0, -14),
		Vector3(-9, 0, -16), Vector3(20, 0, 0), Vector3(-20, 0, 0),
	]
	for i in spots.size():
		var enemy: Node3D = scenes[i % scenes.size()].instantiate() as Node3D
		enemy.position = spots[i]
		enemies.add_child(enemy)
