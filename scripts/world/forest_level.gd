extends Node3D
## 新森林关卡：按《森林.docx》俯视图生成真正的横向长方形地形。
## 深绿森林底 + 按图生成的曲折白路 + 蓝色河面 + 两座木桥 + 森林树墙。
## 玩家从左侧出生，沿白路走到右侧圣殿门。旧竞技场 main.tscn 保留作教学。

const MAP_PATH := "res://assets/sprites/forest_map.png"
const WORLD := Vector2(200.0, 96.0)
const HALF := Vector2(WORLD.x * 0.5, WORLD.y * 0.5)
const CELL := 4.0
const GRID_W := 50
const GRID_H := 24
const PATH_STEP := 2.0

const HALL_POSITIONS := [
	Vector3(-61, 0, 16),
	Vector3(-56, 0, -16),
	Vector3(45, 0, 21),
	Vector3(45, 0, -12),
]
const GUARDIAN_POSITIONS := [
	Vector3(-22, 0, -36),
	Vector3(22, 0, -36),
]
const PLAYER_START := Vector3(-78, 0, 14)
const TEMPLE_POS := Vector3(91, 0, -5)
const HIDDEN_POS := Vector3(-86, 0, 30)

const HALL_SCRIPT := preload("res://scripts/world/micro_spirit_hall.gd")
const GATE_SCRIPT := preload("res://scripts/world/temple_gate.gd")
const GUARDIAN_SCRIPT := preload("res://scripts/world/guardian_shrine.gd")
const HIDDEN_SCRIPT := preload("res://scripts/world/hidden_cache.gd")

enum Kind { FOREST, PATH, WATER, BRIDGE }

@onready var enemies: Node3D = $Enemies

var phase: int = 0
var time_left: float = 0.0
var difficulty: float = 0.0
var _img: Image = null


func is_new_forest() -> bool:
	return true


func _ready() -> void:
	add_to_group("level")
	var tex := load(MAP_PATH) as Texture2D
	if tex != null:
		_img = tex.get_image()
	_hide_old_props()
	_build_forest_base()
	_build_path_water()
	_build_forest_walls()
	_build_ground_collision()
	_build_boundary()
	_build_walkable_walls()
	_build_spawn_ring()
	_place_player()
	_build_halls()
	_build_guardians()
	_build_hidden_cache()
	_build_temple_gate()
	_spawn_enemies()


func _hide_old_props() -> void:
	var parent := get_parent()
	var old_ground := parent.get_node_or_null("Ground") as Node3D
	if old_ground != null:
		old_ground.visible = false
	var props := parent.get_node_or_null("Props") as Node3D
	if props != null:
		props.visible = false


## 深绿森林底；不是把图贴地上。
func _build_forest_base() -> void:
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(WORLD.x, 0.3, WORLD.y)
	base.mesh = bm
	base.position = Vector3(0, -0.17, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.24, 0.11)
	mat.roughness = 1.0
	base.material_override = mat
	add_child(base)


## 按图生成白路、河面、木桥三块地形网格。
func _build_path_water() -> void:
	if _img == null:
		return
	var path := SurfaceTool.new()
	var water := SurfaceTool.new()
	var bridge := SurfaceTool.new()
	path.begin(Mesh.PRIMITIVE_TRIANGLES)
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	bridge.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx: int = int(WORLD.x / PATH_STEP)
	var ny: int = int(WORLD.y / PATH_STEP)
	for gy in ny:
		for gx in nx:
			var x0 := -HALF.x + float(gx) * PATH_STEP
			var z0 := -HALF.y + float(gy) * PATH_STEP
			var px := int((float(gx) + 0.5) * float(_img.get_width()) / float(nx))
			var py := int((float(gy) + 0.5) * float(_img.get_height()) / float(ny))
			var kind := _kind_at(px, py)
			var st: SurfaceTool = null
			if kind == Kind.PATH:
				st = path
			elif kind == Kind.WATER:
				st = water
			elif kind == Kind.BRIDGE:
				st = bridge
			if st == null:
				continue
			var y := 0.015 if kind == Kind.BRIDGE else 0.005 if kind == Kind.WATER else 0.01
			_add_quad(st, x0, z0, PATH_STEP, y)
	_add_surface(path, "Path", Color(0.86, 0.82, 0.69), 0.0)
	_add_surface(water, "Water", Color(0.10, 0.33, 0.52), 0.15)
	_add_surface(bridge, "Bridge", Color(0.42, 0.28, 0.16), 0.0)


func _add_quad(st: SurfaceTool, x0: float, z0: float, step: float, y: float) -> void:
	var p := [Vector3(x0, y, z0), Vector3(x0 + step, y, z0),
			Vector3(x0 + step, y, z0 + step), Vector3(x0, y, z0 + step)]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for idx in [0, 1, 2, 0, 2, 3]:
		st.set_normal(Vector3.UP)
		st.set_uv(uvs[idx])
		st.add_vertex(p[idx])


func _add_surface(st: SurfaceTool, name: String, color: Color, emission: float) -> void:
	var mesh := st.commit()
	if mesh == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission
	mi.material_override = mat
	add_child(mi)


## 森林边缘的低矮树墙：绿色格子只要挨着路/水/桥，就长一丛。
func _build_forest_walls() -> void:
	if _img == null:
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.06, 0.30, 0.12)
	for gy in GRID_H:
		for gx in GRID_W:
			var px := int((float(gx) + 0.5) * float(_img.get_width()) / float(GRID_W))
			var py := int((float(gy) + 0.5) * float(_img.get_height()) / float(GRID_H))
			if _kind_at(px, py) != Kind.FOREST:
				continue
			if not _touches_open(gx, gy):
				continue
			var wall := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = CELL * 0.42
			cm.bottom_radius = CELL * 0.55
			cm.height = 1.5
			cm.radial_segments = 6
			wall.mesh = cm
			wall.position = Vector3(-HALF.x + (float(gx) + 0.5) * CELL,
					0.75, -HALF.y + (float(gy) + 0.5) * CELL)
			wall.material_override = mat
			add_child(wall)


func _touches_open(gx: int, gy: int) -> bool:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = gx + d.x
		var ny: int = gy + d.y
		if nx < 0 or ny < 0 or nx >= GRID_W or ny >= GRID_H:
			continue
		var px := int((float(nx) + 0.5) * float(_img.get_width()) / float(GRID_W))
		var py := int((float(ny) + 0.5) * float(_img.get_height()) / float(GRID_H))
		if _kind_at(px, py) != Kind.FOREST:
			return true
	return false


func _kind_at(px: int, py: int) -> int:
	if py < 62:
		return Kind.FOREST
	if px >= 580 and px <= 820:
		if (py >= 390 and py <= 445) or (py >= 460 and py <= 515):
			return Kind.BRIDGE
		return Kind.WATER
	var c := _img.get_pixel(px, py)
	if c.g > 0.35 and c.g > c.r + 0.06 and c.g > c.b + 0.03:
		return Kind.FOREST
	if c.r > 0.35 and c.g < 0.32 and c.b < 0.32:
		return Kind.FOREST
	return Kind.PATH


## 旧地面碰撞只有 150×150；新地图 200×96，补一块完整地面。
func _build_ground_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "MapGroundCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WORLD.x, 0.5, WORLD.y)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(0, -0.25, 0)
	add_child(body)


func _build_boundary() -> void:
	for i in 4:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(WORLD.x + 4.0, 8.0, 2.0) if i < 2 				else Vector3(2.0, 8.0, WORLD.y + 4.0)
		shape.shape = box
		body.add_child(shape)
		body.position = [Vector3(0, 0, -HALF.y), Vector3(0, 0, HALF.y),
				Vector3(-HALF.x, 0, 0), Vector3(HALF.x, 0, 0)][i]
		add_child(body)


## 森林/河面挡墙；白路和桥可走。按 4×4 世界单位合并成横向长条。
func _build_walkable_walls() -> void:
	if _img == null:
		return
	var iw := float(_img.get_width())
	var ih := float(_img.get_height())
	for gy in GRID_H:
		var run_start := -1
		for gx in GRID_W + 1:
			var blocked := false
			if gx < GRID_W:
				var px := int((float(gx) + 0.5) * iw / float(GRID_W))
				var py := int((float(gy) + 0.5) * ih / float(GRID_H))
				blocked = _kind_at(px, py) != Kind.PATH and _kind_at(px, py) != Kind.BRIDGE
			if blocked and run_start < 0:
				run_start = gx
			elif not blocked and run_start >= 0:
				_add_wall_run(run_start, gx - run_start, gy)
				run_start = -1


func _add_wall_run(start: int, length: int, row: int) -> void:
	if length <= 0:
		return
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(float(length) * CELL, 3.0, CELL)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(
			-HALF.x + (float(start) + float(length) * 0.5) * CELL,
			1.5,
			-HALF.y + (float(row) + 0.5) * CELL)
	add_child(body)


func _build_spawn_ring() -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.2
	tm.outer_radius = 1.7
	tm.rings = 24
	tm.ring_segments = 12
	ring.mesh = tm
	ring.position = PLAYER_START + Vector3(0, 0.08, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.45, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.4, 0.9)
	mat.emission_energy_multiplier = 0.8
	ring.material_override = mat
	add_child(ring)


func _place_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		player.global_position = PLAYER_START


func _build_halls() -> void:
	for i in mini(HALL_POSITIONS.size(), Mage.all.size()):
		var hall := Area3D.new()
		hall.set_script(HALL_SCRIPT)
		hall.set("element_index", i)
		hall.position = HALL_POSITIONS[i]
		add_child(hall)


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
	cache.position = HIDDEN_POS
	add_child(cache)


func _build_temple_gate() -> void:
	var gate := Area3D.new()
	gate.set_script(GATE_SCRIPT)
	gate.set("source_dimension", "forest")
	gate.position = TEMPLE_POS
	add_child(gate)


func _spawn_enemies() -> void:
	var scenes := [
		load("res://scenes/enemies/slime.tscn"),
		load("res://scenes/enemies/goblin.tscn"),
		load("res://scenes/enemies/beast.tscn"),
	]
	var spots := [
		Vector3(-50, 0, -20), Vector3(30, 0, 10),
		Vector3(60, 0, 25), Vector3(-30, 0, 30),
		Vector3(0, 0, 12), Vector3(70, 0, -20),
	]
	for i in spots.size():
		var enemy: Node3D = scenes[i % scenes.size()].instantiate() as Node3D
		enemy.position = spots[i]
		enemies.add_child(enemy)
