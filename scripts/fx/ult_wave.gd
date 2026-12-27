class_name UltWave
extends Node3D
## O 大招「光波」（2026-12-23）：沿一条**直线**朝指定方向推进的月牙光波。
##
## 不是以主角为圆心的范围伤害 —— 光波只扫过自己走过的那条带子（宽 half_width×2、长 max_range），
## 沿路径碰到的每个敌人**各吃一次**伤害并被沿波的方向击退；侧边、背后、射程外的敌人都不吃。
## 贴图上方（+Y）= 光波前进方向；在 X/Y 平面（海洋游泳）或 X/Z 平面（其它关卡）里旋转对齐。

const WATER_TEX := "res://assets/sprites/fx/ult_wave_water.png"
const BONE_TEX := "res://assets/sprites/fx/ult_wave_bone.png"
const FROST_TEX := "res://assets/sprites/fx/ult_frost.png"
## 光波视觉长度（沿前进方向）—— 与命中判定的带宽一致
const VISUAL_LENGTH := 5.2
const SPEED := 26.0

var _origin: Vector3 = Vector3.ZERO
var _dir: Vector3 = Vector3.RIGHT
var _speed: float = SPEED
var _max_range: float = 24.0
var _range: float = 0.0
var _half_width: float = 2.0
var _half_len: float = VISUAL_LENGTH * 0.5
var _damage: float = 0.0
var _element: int = 0
var _knockback: float = 7.0
var _swim: bool = false
var _hits: Dictionary = {}
var _hit_count: int = 0
var _on_first_hit: Callable = Callable()
var _strict_range: bool = false


## 在 at 生成一道光波：dir 方向、半径 max_range、带宽 half_width×2、伤害 damage（已乘好倍率）。
static func spawn(at: Vector3, dir: Vector3, element: int, damage: float, max_range: float,
		half_width: float, knockback: float, texture_path: String,
		on_first_hit: Callable = Callable(), strict_range: bool = false) -> UltWave:
	var loop := Engine.get_main_loop()
	var tree := loop as SceneTree
	if tree == null or tree.current_scene == null:
		return null
	var swim := PlayerEffects.swimming
	var d := Vector3(dir.x, dir.y, 0.0) if swim else Vector3(dir.x, 0.0, dir.z)
	if d.length() < 0.001:
		d = Vector3.RIGHT
	var w := UltWave.new()
	w._swim = swim
	w._dir = d.normalized()
	w._origin = at if swim else Vector3(at.x, at.y, at.z)
	w._origin.z = 0.0 if swim else w._origin.z
	w._speed = SPEED
	w._max_range = max_range
	w._range = 0.0
	w._half_width = half_width
	w._half_len = VISUAL_LENGTH * 0.5
	w._damage = damage
	w._element = element
	w._knockback = knockback
	w._on_first_hit = on_first_hit
	w._strict_range = strict_range
	var quad := QuadMesh.new()
	quad.size = Vector2(half_width * 2.0, VISUAL_LENGTH)
	w._mesh = MeshInstance3D.new()
	w._mesh.mesh = quad
	w._mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	if ResourceLoader.exists(texture_path):
		mat.albedo_texture = load(texture_path) as Texture2D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	w._mesh.material_override = mat
	w.add_child(w._mesh)
	tree.current_scene.add_child(w)
	w.add_to_group("ult_wave")
	w._apply_transform()
	return w


func _physics_process(delta: float) -> void:
	_range += _speed * delta
	_apply_transform()
	_check_hits()
	if _range >= _max_range:
		queue_free()


## 朝向：贴地关卡躺平（绕 X -90° 再绕 Y）；游泳关卡正对相机（绕 Z）。
func _apply_transform() -> void:
	var basis: Basis
	if _swim:
		basis = Basis(Vector3.BACK, atan2(-_dir.x, _dir.y))
	else:
		basis = Basis(Vector3.UP, atan2(-_dir.x, -_dir.z)) * Basis(Vector3.RIGHT, -PI * 0.5)
	var at := _origin + _dir * _range
	if not _swim:
		at += Vector3.UP * 0.08
	global_transform = Transform3D(basis, at)


func _check_hits() -> void:
	for node in get_tree().get_nodes_in_group("enemy"):
		var e := node as Node3D
		if e == null or not e.has_method("take_damage"):
			continue
		if _hits.has(e.get_instance_id()):
			continue
		if e.has_method("is_dead") and e.is_dead():
			continue
		var off: Vector3 = e.global_position - _origin
		if _swim:
			off.z = 0.0
		else:
			off.y = 0.0
		var along := off.dot(_dir)
		if _strict_range:
			if along < 0.0 or along > _max_range:
				continue
		elif along < -_half_len or along > _max_range + _half_len:
			continue
		if absf(along - _range) > _half_len:
			continue
		if (off - _dir * along).length() > _half_width:
			continue
		_hits[e.get_instance_id()] = true
		_hit_count += 1
		var kind: Variant = e.get("element")
		var defender_kind: int = int(kind) if kind != null else -1
		e.take_damage(_damage * Elements.effectiveness(_element, defender_kind), _dir, _knockback,
				Elements.effectiveness_color(_element, defender_kind))
		if _hit_count == 1 and _on_first_hit.is_valid():
			_on_first_hit.call()


var _mesh: MeshInstance3D
