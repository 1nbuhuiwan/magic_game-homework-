extends Node3D
## 森林 P0 新美术的独立装配层：只换视觉，不碰 forest_level 的桥梁/碰撞逻辑。

const TREE_TEX := [
	preload("res://assets/sprites/environment/forest/trees/env_forest_tree_broadleaf_a.png"),
	preload("res://assets/sprites/environment/forest/trees/env_forest_tree_broadleaf_b.png"),
	preload("res://assets/sprites/environment/forest/trees/env_forest_tree_broadleaf_c.png"),
]
const BUSH_TEX := [
	preload("res://assets/sprites/environment/forest/bushes/env_forest_bush_a.png"),
	preload("res://assets/sprites/environment/forest/bushes/env_forest_bush_b.png"),
	preload("res://assets/sprites/environment/forest/bushes/env_forest_bush_c.png"),
]
const BOULDER_TEX := [
	preload("res://assets/sprites/environment/forest/rocks/env_forest_rock_boulder_a.png"),
	preload("res://assets/sprites/environment/forest/rocks/env_forest_rock_boulder_b.png"),
	preload("res://assets/sprites/environment/forest/rocks/env_forest_rock_boulder_c.png"),
]
const SMALL_ROCK_TEX := [
	preload("res://assets/sprites/environment/forest/rocks/env_forest_rock_small_a.png"),
	preload("res://assets/sprites/environment/forest/rocks/env_forest_rock_small_b.png"),
	preload("res://assets/sprites/environment/forest/rocks/env_forest_rock_small_c.png"),
]
const STUMP_TEX := preload("res://assets/sprites/environment/forest/trees/env_forest_tree_stump.png")
const FENCE_TEX := preload("res://assets/sprites/environment/forest/props/env_forest_prop_fence.png")
const SIGN_TEX := preload("res://assets/sprites/environment/forest/props/env_forest_prop_signpost.png")
const GRASS_TEX := preload("res://assets/sprites/environment/forest/ground/env_forest_ground_grass.png")
const PATH_TEX := preload("res://assets/sprites/environment/forest/ground/env_forest_ground_path.png")
const BANK_TEX := preload("res://assets/sprites/environment/forest/ground/env_forest_ground_riverbank.png")
const WATER_BODY_SHEET := preload("res://assets/sprites/environment/forest/water/env_forest_water_body_sheet.png")
const WATER_GLINT_SHEET := preload("res://assets/sprites/environment/forest/water/env_forest_water_glint_sheet.png")
const WATER_FOAM_SHEET := preload("res://assets/sprites/environment/forest/water/env_forest_water_foam_sheet.png")
const WATER_SHALLOW := preload("res://assets/sprites/environment/forest/water/env_forest_water_shallow.png")
const WATER_REFLECTION := preload("res://assets/sprites/environment/forest/water/env_forest_water_reflection.png")
const BUSH_SCENE := preload("res://scenes/props/bush.tscn")
const ROCK_SCENE := preload("res://scenes/props/rock.tscn")
const STUMP_SCENE := preload("res://scenes/props/stump.tscn")
const FENCE_SCENE := preload("res://scenes/props/fence.tscn")
const SIGN_SCENE := preload("res://scenes/props/signpost.tscn")

const PIXEL := 0.022
const LANDMARKS := [
	Vector3(-78, 0, 14), Vector3(-61, 0, 16), Vector3(-56, 0, -16),
	Vector3(45, 0, 21), Vector3(45, 0, -12), Vector3(-22, 0, -36),
	Vector3(22, 0, -36), Vector3(-86, 0, 30), Vector3(91, 0, -5),
]

var _level: Node3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_level = get_parent() as Node3D
	_rng.seed = 20261125
	await get_tree().process_frame
	await get_tree().process_frame
	if _level == null:
		return
	_upgrade_trees()
	_upgrade_ground()
	_build_grass_detail()
	_build_water()
	_scatter()


func _upgrade_trees() -> void:
	var i := 0
	for child in _level.get_children():
		if not (child is Node3D) or not String(child.name).begins_with("Tree"):
			continue
		var sprite := child.get_node_or_null("Sprite") as Sprite3D
		if sprite == null:
			continue
		var tex: Texture2D = TREE_TEX[i % TREE_TEX.size()]
		sprite.texture = tex
		sprite.texture_filter = 0
		sprite.pixel_size = PIXEL
		sprite.offset = Vector2(0, tex.get_height() * 0.5)
		i += 1


func _upgrade_ground() -> void:
	var ground := _level.get_node_or_null("Ground") as MeshInstance3D
	if ground == null:
		return
	var mat := ground.material_override as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("grass_tex", GRASS_TEX)
	mat.set_shader_parameter("dirt_tex", PATH_TEX)


func _build_grass_detail() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "GrassDetail"
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(200.0, 96.0)
	mi.mesh = mesh
	mi.position = Vector3(0.0, 0.015, 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/forest_grass_detail.gdshader")
	mat.set_shader_parameter("map_mask", load("res://assets/sprites/forest_map.png"))
	mat.set_shader_parameter("grass_tex", GRASS_TEX)
	mi.material_override = mat
	add_child(mi)


func _build_water() -> void:
	var body := _animated(WATER_BODY_SHEET, 6, 128, 128, 8.0)
	var glint := _animated(WATER_GLINT_SHEET, 4, 128, 128, 8.0)
	var foam := _animated(WATER_FOAM_SHEET, 4, 32, 16, 8.0)
	_water_plane("WaterBody", Vector2(17.4, 87.34), Vector3(1.45, 0.05, 4.33),
			body, false, Vector3(6.17, 31.0, 1.0))
	_water_plane("WaterGlint", Vector2(17.4, 87.34), Vector3(1.45, 0.053, 4.33),
			glint, true, Vector3(6.17, 31.0, 1.0))
	_water_plane("WaterReflection", Vector2(1.4, 87.34), Vector3(8.45, 0.046, 4.33),
			WATER_REFLECTION, true, Vector3(1.0, 31.0, 1.0))
	for side: float in [-1.0, 1.0]:
		var x: float = 1.45 + side * 8.1
		_water_plane("WaterShallow", Vector2(1.2, 87.34), Vector3(x, 0.052, 4.33),
				WATER_SHALLOW, true, Vector3(0.425, 31.0, 1.0))
		var bank_x: float = 1.45 + side * 8.7
		_water_plane("WaterBank", Vector2(0.7, 87.34), Vector3(bank_x, 0.045, 4.33),
				BANK_TEX, true, Vector3(0.5, 44.0, 1.0))
		var foam_x: float = 1.45 + side * 8.55
		_water_plane("WaterFoam", Vector2(0.35, 87.34), Vector3(foam_x, 0.055, 4.33),
				foam, true, Vector3(0.5, 249.0, 1.0))


func _water_plane(node_name: String, size_px: Vector2, pos: Vector3,
		tex: Texture2D, alpha: bool, uv: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := PlaneMesh.new()
	mesh.size = size_px
	mi.mesh = mesh
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_scale = uv
	if alpha:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	add_child(mi)


func _animated(sheet: Texture2D, frames: int, fw: int, fh: int, fps: float) -> AnimatedTexture:
	var anim := AnimatedTexture.new()
	anim.frames = frames
	anim.speed_scale = 1.0
	for i in frames:
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = Rect2(i * fw, 0, fw, fh)
		frame.filter_clip = true
		anim.set_frame_texture(i, frame)
		anim.set_frame_duration(i, 1.0 / fps)
	return anim


func _scatter() -> void:
	# 零散灌木：全图草地随机
	for i in 28:
		_spawn_bush(_forest_point())
	# 灌木丛：先在草地上找一个中心，再在 2.2m 内成簇
	for i in 16:
		var center := _forest_point()
		if center == Vector3.ZERO:
			continue
		for j in _rng.randi_range(2, 4):
			var p := center + Vector3(
					_rng.randf_range(-2.2, 2.2), 0.0, _rng.randf_range(-2.2, 2.2))
			if _is_forest(p):
				_spawn_bush(p)
	# 出生点附近补几丛，保证开局视野里能看到新灌木
	var start := Vector3(-78.0, 0.0, 14.0)
	for i in 10:
		var p := start + Vector3(
				_rng.randf_range(-12.0, 12.0), 0.0, _rng.randf_range(-12.0, 12.0))
		if _is_forest(p) and p.distance_to(start) > 3.0:
			_spawn_bush(p)
	for i in 10:
		_spawn_prop(ROCK_SCENE, BOULDER_TEX[i % BOULDER_TEX.size()], _forest_point(), Vector2(0, 32))
	for i in 18:
		_spawn_small_rock(SMALL_ROCK_TEX[i % SMALL_ROCK_TEX.size()], _forest_point())
	for i in 5:
		_spawn_prop(STUMP_SCENE, STUMP_TEX, _forest_point(), Vector2(0, 26))
	var halls: Array[Vector3] = [
		Vector3(-61, 0, 16), Vector3(-56, 0, -16), Vector3(45, 0, 21), Vector3(45, 0, -12)]
	for i in 4:
		var hall: Vector3 = halls[i]
		var p: Vector3 = hall + Vector3(3.2, 0, 0)
		if _is_forest(p):
			_spawn_prop(FENCE_SCENE, FENCE_TEX, p, Vector2(0, 32))
	for p in [Vector3(-74, 0, 14), Vector3(-58, 0, 16), Vector3(45, 0, 18)]:
		_spawn_prop(SIGN_SCENE, SIGN_TEX, p, Vector2(0, 32))


func _spawn_bush(pos: Vector3) -> void:
	if pos == Vector3.ZERO:
		return
	_spawn_prop(BUSH_SCENE, BUSH_TEX[_rng.randi() % BUSH_TEX.size()], pos, Vector2(0, 32))


func _spawn_prop(scene: PackedScene, tex: Texture2D, pos: Vector3, _off: Vector2) -> void:
	if pos == Vector3.ZERO:
		return
	var node := scene.instantiate() as Node3D
	var sprite := node.get_node_or_null("Sprite") as Sprite3D
	if sprite != null:
		sprite.texture = tex
		sprite.texture_filter = 0
		sprite.pixel_size = PIXEL
		sprite.offset = Vector2(0, tex.get_height() * 0.5)
	node.position = pos
	add_child(node)


func _spawn_small_rock(tex: Texture2D, pos: Vector3) -> void:
	if pos == Vector3.ZERO:
		return
	var node := Node3D.new()
	var sprite := Sprite3D.new()
	sprite.texture = tex
	sprite.texture_filter = 0
	sprite.pixel_size = PIXEL
	sprite.offset = Vector2(0, tex.get_height() * 0.5)
	sprite.alpha_cut = 1
	sprite.cast_shadow = 0
	node.add_child(sprite)
	node.position = pos
	add_child(node)


func _forest_point() -> Vector3:
	for i in 60:
		var p := Vector3(_rng.randf_range(-98.0, 98.0), 0.0, _rng.randf_range(-46.0, 46.0))
		if not _is_forest(p):
			continue
		var clear := true
		for l in LANDMARKS:
			if p.distance_to(l) < 5.0:
				clear = false
				break
		if clear:
			return p
	return Vector3.ZERO


func _is_forest(p: Vector3) -> bool:
	if _level == null or not _level.has_method("_kind_at_world"):
		return true
	return int(_level._kind_at_world(p)) == 0
