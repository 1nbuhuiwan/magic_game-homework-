class_name MeleeSweepFx
extends MeshInstance3D
## 近战挥砍表现（重做版，2026-10-10）。
##
## 四条硬约束（前四轮“远处/背后出现大月牙”的教训，改之前先读）：
## 1. **挂在主角身下**：spawn 时 parent 就是主角节点 —— 哪怕别的逻辑全错，
##    它也会跟着主角走，物理上不可能留在原地。
## 2. **不存生成点快照**：每帧从主角的 global_position 重算 global_transform
##    （位置 + 朝向），所以不存在“某个旧坐标”能把它留在远处。
## 3. 只活 0.15 秒就自己 queue_free，不会攒下来。
## 4. 形状是**贴地的浅色扇形短弧**，范围就是近战判定（半径 / 半角见调用方）。
##    （例外：海洋侧视关卡的游泳模式 `PlayerEffects.swimming` 下改为正对相机的
##    横幅扇形，在 X/Y 平面上绕 Z 轴旋转 —— 贴地弧从侧面看只是一条线。）
##    ⚠️ **不要**再回到“选一个目标、朝它画一道弧”的写法 —— 那是四轮 bug 的来源。

const SWEEP_TEXTURE := preload("res://assets/sprites/melee_sweep.png")
## 贴图里弧带落在半宽的哪个比例上（用它反推四边形要多大）
const ARC_RADIUS_RATIO := 0.85
## 一次挥砍表现活多久
const LIFE := 0.15
## 从生成到消失的放大范围（别拉太开，不然叠刀时一大一小很明显）
const GROW_FROM := 0.92
const GROW_TO := 1.04

var _owner: Node3D
var _angle := 0.0
var _life := 0.0
var _mat: StandardMaterial3D
var _base_alpha := 1.0
var _swim: bool = false


static func spawn(owner_body: Node3D, direction: Vector3, radius: float,
		color: Color = Color(1.0, 1.0, 1.0, 1.0)) -> MeleeSweepFx:
	if owner_body == null or not is_instance_valid(owner_body):
		return null
	var swimming := PlayerEffects.swimming
	var dir := Vector3(direction.x, direction.y, 0.0) if swimming else Vector3(direction.x, 0.0, direction.z)
	if dir.length_squared() < 0.0001:
		dir = Vector3.UP if swimming else Vector3.FORWARD
	dir = dir.normalized()
	var node := MeleeSweepFx.new()
	var quad := QuadMesh.new()
	# 贴图里弧带在半径 0.85×半宽处，所以四边形要放这么大才让弧落在 radius 上
	var side := radius / ARC_RADIUS_RATIO * 2.0
	quad.size = Vector2(side, side)
	node.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = SWEEP_TEXTURE
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = color
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node._mat = mat
	node._base_alpha = color.a
	node._owner = owner_body
	# 贴图的“上”= 攻击方向：贴地时从 -Z 转到 dir（atan2(-x,-z)）；
	# 侧视游泳时从 +Y 转到 dir（atan2(-x, y)）。
	node._swim = swimming
	node._angle = atan2(-dir.x, dir.y) if swimming else atan2(-dir.x, -dir.z)
	# 直接挂在主角身下（锚死），位置和朝向每帧再重算一遍（双保险）
	owner_body.add_child(node)
	node.add_to_group("fx_melee")
	node._refresh(GROW_FROM)
	return node


func _process(delta: float) -> void:
	_life += delta
	var t := clampf(_life / LIFE, 0.0, 1.0)
	if not is_instance_valid(_owner):
		queue_free()
		return
	_refresh(lerpf(GROW_FROM, GROW_TO, t))
	var color := _mat.albedo_color
	color.a = _base_alpha * (1.0 - t)
	_mat.albedo_color = color
	if t >= 1.0:
		queue_free()


## 位置 + 朝向都从主角现算：先绕 X 转 -90° 放平，再绕 Y 转到攻击方向。
func _refresh(grow: float) -> void:
	var basis: Basis
	if _swim:
		basis = Basis(Vector3.BACK, _angle)
	else:
		basis = Basis(Vector3.UP, _angle) * Basis(Vector3.RIGHT, -PI * 0.5)
	basis = basis.scaled(Vector3(grow, grow, grow))
	var at := _owner.global_position if _swim else _owner.global_position + Vector3.UP * 0.07
	global_transform = Transform3D(basis, at)
