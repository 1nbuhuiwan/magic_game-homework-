class_name TownHouse
extends StaticBody3D
## 真 3D 的房子。
##
## 之前用广告牌画房子，问题很直接：**广告牌永远转向相机**，而相机跟着主角走，
## 于是房子会跟着视角滑。房子是对称性最差的道具（有明确的正反面、有厚度），
## 所以这里不用精灵，直接用几何体搭：
##
##   墙   BoxMesh   一个立方体
##   屋顶 PrismMesh 三棱柱 = 双坡屋顶
##   门窗 薄板      贴在墙面上，凸出一点点
##   木构架 细长盒子 四根角柱 + 一圈横梁
##
## 描边用「反向外壳」：同一个网格用带 grow 的材质再画一遍，翻转法线涂成墨色。
## 渲染出来就是一圈轮廓，和精灵那套 1 像素描边观感一致。

const INK := Color(0.118, 0.094, 0.149)
const SPRITES := "res://assets/sprites"

@export_group("尺寸")
@export var footprint := Vector2(4.6, 4.6)
@export var wall_height := 2.4
@export var roof_height := 2.5
@export var eave_overhang := 0.32

@export_group("外观")
@export var roof_color := Color(0.71, 0.31, 0.25)
@export var with_chimney := true
## 面朝 +Z 的那面开门（也就是朝着镜头、玩家走过来的那一面）
@export var door_side: float = 1.0

var _outline: StandardMaterial3D


func _ready() -> void:
	_outline = _outline_material()
	_build_shell()
	_build_timber()
	_build_openings()
	_build_roof()
	if with_chimney:
		_build_chimney()
	_build_collision()


# ── 拼装 ───────────────────────────────────────────────────────────────


func _build_shell() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(footprint.x, wall_height, footprint.y)
	_add(mesh, _textured("house_wall", Color.WHITE, Vector3(2.0, 1.0, 2.0)),
			Vector3(0, wall_height * 0.5, 0))


func _build_timber() -> void:
	var post := BoxMesh.new()
	post.size = Vector3(0.26, wall_height, 0.26)
	var wood := _solid(WOOD_COLOR)
	var hx := footprint.x * 0.5 + 0.02
	var hz := footprint.y * 0.5 + 0.02
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add(post, wood, Vector3(hx * sx, wall_height * 0.5, hz * sz))
	# 一圈横梁：四根细盒子围起来
	var beam_x := BoxMesh.new()
	beam_x.size = Vector3(footprint.x, 0.24, 0.26)
	var beam_z := BoxMesh.new()
	beam_z.size = Vector3(0.26, 0.24, footprint.y)
	var top := wall_height - 0.2
	for sz in [-1.0, 1.0]:
		_add(beam_x, wood, Vector3(0, top, hz * sz))
	for sx in [-1.0, 1.0]:
		_add(beam_z, wood, Vector3(hx * sx, top, 0))


func _build_openings() -> void:
	var front := footprint.y * 0.5 + 0.03
	var side := footprint.x * 0.5 + 0.03
	# 门
	var door := BoxMesh.new()
	door.size = Vector3(1.15, 2.05, 0.12)
	_add(door, _textured("house_door"), Vector3(0, 1.02, front * door_side))
	# 正面的两扇窗
	var win := BoxMesh.new()
	win.size = Vector3(1.0, 1.0, 0.12)
	var win_mat := _textured("house_window")
	for sx in [-1.0, 1.0]:
		_add(win, win_mat, Vector3(sx * 1.6, 1.75, front * door_side))
	# 侧面一扇（转了 90°，薄边朝 X）
	var win_side := BoxMesh.new()
	win_side.size = Vector3(0.12, 1.0, 1.0)
	_add(win_side, win_mat, Vector3(-side, 1.75, 0.9))


func _build_roof() -> void:
	# PrismMesh 的屋脊是沿 Z 的；转 90° 让屋脊沿 X，两坡朝着 ±Z
	var mesh := PrismMesh.new()
	mesh.size = Vector3(footprint.y + eave_overhang * 2, roof_height,
			footprint.x + eave_overhang * 2)
	var xform := Transform3D(Basis(Vector3.UP, PI * 0.5),
			Vector3(0, wall_height + roof_height * 0.5, 0))
	_add(mesh, _textured("house_roof", roof_color, Vector3(3.5, 2.0, 3.5)),
			Vector3.ZERO, xform)


func _build_chimney() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.72, 1.9, 0.72)
	_add(mesh, _textured("house_wall", Color(0.86, 0.86, 0.9), Vector3(1.0, 1.0, 1.0)),
			Vector3(footprint.x * 0.26, wall_height + roof_height * 0.78,
					-footprint.y * 0.24))


func _build_collision() -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(footprint.x, wall_height, footprint.y)
	shape.shape = box
	shape.position = Vector3(0, wall_height * 0.5, 0)
	add_child(shape)


# ── 工具 ───────────────────────────────────────────────────────────────


const WOOD_COLOR := Color(0.42, 0.27, 0.16)


## 加一块几何体，同时补一个反向外壳当描边。
func _add(mesh: Mesh, mat: Material, pos: Vector3,
		rot: Transform3D = Transform3D.IDENTITY) -> void:
	var body := MeshInstance3D.new()
	body.mesh = mesh
	body.material_override = mat
	body.transform = rot.translated(pos)
	add_child(body)

	var line := MeshInstance3D.new()
	line.mesh = mesh
	line.material_override = _outline
	line.transform = body.transform
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)


func _solid(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	return mat


func _textured(tex_name: String, tint: Color = Color.WHITE,
		scale: Vector3 = Vector3.ONE) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("%s/%s.png" % [SPRITES, tex_name])
	mat.albedo_color = tint
	mat.uv1_scale = scale
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.95
	return mat


## 描边材质：同一个网格放大一圈、只画背面、涂成墨色。
func _outline_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = INK
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.grow = true
	mat.grow_amount = 0.028
	mat.cull_mode = BaseMaterial3D.CULL_FRONT
	return mat
