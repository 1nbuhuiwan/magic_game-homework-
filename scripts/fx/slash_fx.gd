class_name SlashFx
extends MeshInstance3D
## 斩击特效：贴地的一道人字形弧光，朝攻击方向扫出去，边扫边淡。
##
## 用**平铺的四边形**而不是广告牌 —— 广告牌会在屏幕空间被摆正，转不了方向，
## 而斩击必须一眼看出是朝哪边砍的。相机是固定 45° 俯角，平铺的弧光读得很清楚。
##
## 贴图里那道月牙是"朝上"的，所以**贴图的正上方 = 攻击方向**
## （贴图见 `tools/gen_slash_fx.py`）。

const SLASH_TEXTURE := preload("res://assets/sprites/slash.png")
## 贴图里月牙落在半径的哪个位置（占半宽的比例）——
## 用它反推四边形要画多大，弧光才会正好出现在想要的距离上。
## 32x32 画布上弧线半径 13.5px，放大 2 倍后是 27px，半宽 32px → 0.85。
const ARC_RADIUS_RATIO := 0.85
## 一次斩击持续多久
const LIFE := 0.20
## 扫过的角度（±弧度）。**保持 0**：弧光要是一直锁在攻击方向上。
##
## 之前这里给的是 0.55（±31°），结果自动砍和手动砍叠在一起时，
## 早一点生成的那道已经扫偏了 30 度 —— 看着就像有个"大的在乱跑"。
## 想加回扫动感就改这个数，但别怪它不指着目标。
const SWEEP := 0.0
## 扩大的幅度（从 spawn 到消失）。以前是 0.62~1.12，叠两道的时候
## 一大一小太明显，所以收窄了。
const GROW_FROM := 0.86
const GROW_TO := 1.06

var _at := Vector3.ZERO
var _dir_angle := 0.0
var _life := 0.0
var _mat: StandardMaterial3D
var _base_alpha := 1.0


static func spawn(at: Vector3, direction: Vector3, radius: float,
		color: Color = Color(0.97, 0.95, 0.88)) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return
	var dir := Vector3(direction.x, 0.0, direction.z)
	if dir.length_squared() < 0.0001:
		dir = Vector3.FORWARD
	dir = dir.normalized()

	var node := SlashFx.new()
	var quad := QuadMesh.new()
	# 月牙只占贴图的上半部分，所以四边形得放大 1/0.42 才能让弧光落在 radius 上
	var side := radius / ARC_RADIUS_RATIO * 2.0
	quad.size = Vector2(side, side)
	node.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = SLASH_TEXTURE
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	node.material_override = mat
	node._mat = mat
	node._base_alpha = color.a
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node._at = at
	# 贴图的"上"转到世界 -Z，所以从 -Z 转到攻击方向的角度是 atan2(-x, -z)
	node._dir_angle = atan2(-dir.x, -dir.z)
	tree.current_scene.add_child(node)
	node.add_to_group("fx_slash")


func _process(delta: float) -> void:
	_life += delta
	var t := clampf(_life / LIFE, 0.0, 1.0)
	var angle := _dir_angle + lerpf(-SWEEP, SWEEP, t)
	var grow := lerpf(GROW_FROM, GROW_TO, t)
	# 先绕 X 转 -90° 把四边形放平，再绕 Y 转到攻击方向
	var basis := Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, -PI * 0.5)
	basis = basis.scaled(Vector3(grow, grow, grow))
	global_transform = Transform3D(basis, _at + Vector3.UP * 0.06)
	var color := _mat.albedo_color
	color.a = _base_alpha * (1.0 - t)
	_mat.albedo_color = color
	if t >= 1.0:
		queue_free()
