extends Node3D
## 新森林关卡：按《森林.docx》俯视图生成的横向长方形地形。
## 地面用着色器把文档图当遮罩，在草地/土路纹理之间平滑过渡；
## 河道/木桥是整块几何；绿色区种旧森林的树。玩家从左侧走到右侧圣殿。

const MAP_PATH := "res://assets/sprites/forest_map.png"
const GROUND_SHADER := "res://assets/shaders/forest_ground.gdshader"
const GRASS_TEX := "res://assets/sprites/ground.png"
const DIRT_TEX := "res://assets/sprites/path.png"
const TREE_SCENE := preload("res://scenes/props/tree.tscn")
const WORLD := Vector2(200.0, 96.0)


## 小地图相机允许活动的矩形（世界坐标）。
## ⚠️ 森林地形是**以原点为中心**的（x ∈ [-100,100]、z ∈ [-48,48]）。
## 这里必须返回居中的矩形；写成 Rect2(Vector2.ZERO, WORLD) 会让相机被夹到
## 地图外的区域，小地图一半是纯黑（用户 2026-11-25 报的就是这个）。
func minimap_bounds() -> Rect2:
	return Rect2(-WORLD * 0.5, WORLD)
const HALF := Vector2(WORLD.x * 0.5, WORLD.y * 0.5)
const CELL := 2.0
const GRID_W := 100
const GRID_H := 48
const ENEMY_CAP := 28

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
const RIVER_CENTER_X := 1.45
const RIVER_WIDTH := 17.4
const RIVER_Z0 := -39.34
const RIVER_Z1 := 48.0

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
var _spawn_cd: float = 3.0


func is_new_forest() -> bool:
	return true


func _ready() -> void:
	add_to_group("level")
	var tex := load(MAP_PATH) as Texture2D
	if tex != null:
		_img = tex.get_image()
	_hide_old_props()
	_build_ground()
	_build_water_bridges()
	_build_forest_trees()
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


func _process(delta: float) -> void:
	_spawn_cd -= delta
	if _spawn_cd > 0.0:
		return
	if enemies.get_child_count() >= ENEMY_CAP:
		_spawn_cd = 2.0
		return
	for i in 2:
		_spawn_one()
	_spawn_cd = 3.0


func _hide_old_props() -> void:
	var parent := get_parent()
	var old_ground := parent.get_node_or_null("Ground") as Node3D
	if old_ground != null:
		old_ground.visible = false
	var props := parent.get_node_or_null("Props") as Node3D
	if props != null:
		props.visible = false


## 一块 200×96 的地面；着色器把图当遮罩，在草地/土路之间平滑混合。
func _build_ground() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts := [
		Vector3(-HALF.x, 0.01, -HALF.y), Vector2(0, 0),
		Vector3(HALF.x, 0.01, -HALF.y), Vector2(1, 0),
		Vector3(HALF.x, 0.01, HALF.y), Vector2(1, 1),
		Vector3(-HALF.x, 0.01, HALF.y), Vector2(0, 1),
	]
	for idx in [0, 1, 2, 0, 2, 3]:
		var v: Vector3 = verts[idx * 2]
		var uv: Vector2 = verts[idx * 2 + 1]
		st.set_normal(Vector3.UP)
		st.set_uv(uv)
		st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load(GROUND_SHADER)
	mat.set_shader_parameter("map_mask", load(MAP_PATH))
	mat.set_shader_parameter("grass_tex", load(GRASS_TEX))
	mat.set_shader_parameter("dirt_tex", load(DIRT_TEX))
	mi.material_override = mat
	add_child(mi)


## 河道/木桥用整块几何，避免瓦片边缘。
func _build_water_bridges() -> void:
	var water := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(RIVER_WIDTH, 0.04, RIVER_Z1 - RIVER_Z0)
	water.mesh = wm
	water.position = Vector3(RIVER_CENTER_X, 0.02, (RIVER_Z0 + RIVER_Z1) * 0.5)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.10, 0.33, 0.52)
	wmat.roughness = 0.5
	water.material_override = wmat
	add_child(water)
	for z in [12.27, 22.37]:
		var bridge := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(RIVER_WIDTH + 0.4, 0.08, 7.9)
		bridge.mesh = bm
		bridge.position = Vector3(RIVER_CENTER_X, 0.06, z)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.42, 0.28, 0.16)
		bridge.material_override = bmat
		add_child(bridge)


## 绿色部分按旧森林的做法种树：草地底 + tree.tscn。
func _build_forest_trees() -> void:
	if _img == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261121
	for gy in range(0, GRID_H, 2):
		for gx in range(0, GRID_W, 2):
			var px := int((float(gx) + 0.5) * float(_img.get_width()) / float(GRID_W))
			var py := int((float(gy) + 0.5) * float(_img.get_height()) / float(GRID_H))
			if _kind_at(px, py) != Kind.FOREST:
				continue
			if rng.randf() > 0.55:
				continue
			var tree: Node3D = TREE_SCENE.instantiate() as Node3D
			# 森林树只做视觉；碰撞全部交给河道，避免卡在树干。
			if tree is StaticBody3D:
				(tree as StaticBody3D).collision_layer = 0
				(tree as StaticBody3D).collision_mask = 0
			tree.position = Vector3(
					-HALF.x + (float(gx) + 0.5) * CELL + rng.randf_range(-1.4, 1.4),
					0.0,
					-HALF.y + (float(gy) + 0.5) * CELL + rng.randf_range(-1.4, 1.4))
			var s := rng.randf_range(0.8, 1.15)
			tree.scale = Vector3(s, s, s)
			add_child(tree)


func _kind_at(px: int, py: int) -> int:
	if py < 62:
		return Kind.FOREST
	if px >= 640 and px <= 760:
		if (py >= 390 and py <= 445) or (py >= 460 and py <= 515):
			return Kind.BRIDGE
		return Kind.WATER
	var c := _img.get_pixel(px, py)
	if c.g > 0.35 and c.g > c.r + 0.06 and c.g > c.b + 0.03:
		return Kind.FOREST
	if c.r > 0.35 and c.g < 0.32 and c.b < 0.32:
		return Kind.FOREST
	return Kind.PATH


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
				var kind := _kind_at(px, py)
				blocked = kind == Kind.WATER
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
		Vector3(-70, 0, -30), Vector3(20, 0, -30),
		Vector3(-20, 0, 40), Vector3(80, 0, 0),
	]
	for i in spots.size():
		var enemy: Node3D = scenes[i % scenes.size()].instantiate() as Node3D
		enemy.position = spots[i]
		enemies.add_child(enemy)


func _spawn_one() -> void:
	var scenes := [
		load("res://scenes/enemies/slime.tscn"),
		load("res://scenes/enemies/goblin.tscn"),
		load("res://scenes/enemies/beast.tscn"),
	]
	var enemy: Node3D = scenes[randi() % scenes.size()].instantiate() as Node3D
	enemy.position = Vector3(randf_range(-90.0, 90.0), 0.0, randf_range(-40.0, 40.0))
	enemies.add_child(enemy)
