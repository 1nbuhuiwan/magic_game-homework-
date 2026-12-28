class_name UltGroundFx
extends MeshInstance3D
## 贴地大招演出（泥人「沼潮迸发」/ 火焰人「熔岩扇爆」）。
##
## 两张素材约定一致：外径/扇形半径约画布半宽的 95%（HALF_RADIUS_RATIO）。
## 贴图上方 = 施放方向；短时扩散到判定半径并淡出，结束后自己 queue_free。
## 素材走运行时 load：美术还没导入时也不会因为 preload 缺失而编译失败。

const HALF_RADIUS_RATIO := 0.95
const LIFE := 0.38
const GROW_FROM := 0.72
const GROW_TO := 1.0
const GROUP := "ult_ground_fx"
const ALL_GROUP := "ult_fx"

var _origin: Vector3 = Vector3.ZERO
var _angle: float = 0.0
var _swim: bool = false
var _life: float = 0.0
var _duration: float = LIFE
var _mat: StandardMaterial3D = null
var _base_alpha: float = 1.0


## 在 at 脚下生成一张贴地层（半径 radius 对齐命中判定），贴图由 texture_path 运行时载入。
static func spawn(at: Vector3, dir: Vector3, radius: float, texture_path: String,
		color: Color = Color.WHITE, lifetime: float = LIFE) -> UltGroundFx:
	var loop := Engine.get_main_loop()
	var tree := loop as SceneTree
	if tree == null or tree.current_scene == null:
		return null
	var swim := PlayerEffects.swimming
	var d := Vector3(dir.x, dir.y, 0.0) if swim else Vector3(dir.x, 0.0, dir.z)
	if d.length_squared() < 0.0001:
		d = Vector3.UP if swim else Vector3.FORWARD
	d = d.normalized()
	var node := UltGroundFx.new()
	var quad := QuadMesh.new()
	# 贴图外径在画布半宽的 95% 处 → 四边形边长按这个比例放大，视觉半径正好等于 radius。
	var side := radius / HALF_RADIUS_RATIO * 2.0
	quad.size = Vector2(side, side)
	node.mesh = quad
	var mat := StandardMaterial3D.new()
	var has_tex := texture_path != "" and ResourceLoader.exists(texture_path)
	if has_tex:
		mat.albedo_texture = load(texture_path) as Texture2D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = Color(color.r, color.g, color.b, color.a if has_tex else 0.0)
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node._mat = mat
	node._base_alpha = color.a if has_tex else 0.0
	node._origin = at if swim else Vector3(at.x, at.y, at.z)
	node._origin.z = 0.0 if swim else node._origin.z
	node._swim = swim
	node._angle = atan2(-d.x, d.y) if swim else atan2(-d.x, -d.z)
	node._duration = maxf(lifetime, 0.01)
	tree.current_scene.add_child(node)
	node.add_to_group(GROUP)
	node.add_to_group(ALL_GROUP)
	node._refresh(GROW_FROM)
	return node


func _process(delta: float) -> void:
	_life += delta
	var t := clampf(_life / _duration, 0.0, 1.0)
	_refresh(lerpf(GROW_FROM, GROW_TO, t))
	var color := _mat.albedo_color
	color.a = _base_alpha * (1.0 - t)
	_mat.albedo_color = color
	if t >= 1.0:
		queue_free()


func _refresh(grow: float) -> void:
	var basis: Basis
	if _swim:
		basis = Basis(Vector3.BACK, _angle)
	else:
		basis = Basis(Vector3.UP, _angle) * Basis(Vector3.RIGHT, -PI * 0.5)
	basis = basis.scaled(Vector3(grow, grow, grow))
	var at := _origin if _swim else _origin + Vector3.UP * 0.08
	global_transform = Transform3D(basis, at)
