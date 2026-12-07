extends Area3D
## 魔法殿堂：森林沿途四处，各给一种自然力量（树 / 河 / 动物 / 秘法）。
##
## 原文（飞书《森林.docx》）：四处魔法殿堂分别为主角提取树、河流、动物、秘法的自然力量；
## 集齐四种才能进圣殿。这里是"建筑 + 交互 + 获得力量的演出"，效果由 ForestPowers 记着。
##
## 两种美术风格（`style`）：
##   · "2d" —— 一整张像素立绘（hall_<theme>_2d.png，256×256），billboard 立起来；
##   · "3d" —— 3D 低模 + 可平铺像素贴图（墙/顶/门/顶饰 + 内部光）。
## 2026-12-07 先做 3D，用户要求再出一版 2D 对比，所以两种都留着、默认 2D。

const POWERS := {
	"tree": {"name": "树之殿堂", "power": "树木的青睐", "color": Color(0.45, 0.62, 0.30)},
	"river": {"name": "河之殿堂", "power": "河流的力量", "color": Color(0.30, 0.62, 0.82)},
	"beast": {"name": "动物之殿堂", "power": "动物的伙伴", "color": Color(0.85, 0.70, 0.38)},
	"arcane": {"name": "秘法之殿堂", "power": "秘法的原卷", "color": Color(0.55, 0.42, 0.78)},
}
const TEX_DIR := "res://assets/sprites/environment/forest/halls/"

@export var power_id: String = "tree"
## "2d" = 整张立绘；"3d" = 低模 + 贴图
@export var style: String = "2d"

var _taken := false
var _label: Label3D
var _wall_mat: StandardMaterial3D
var _door_mat: StandardMaterial3D
var _glow: OmniLight3D
var _sprite: Sprite3D


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	add_to_group("interactable")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(9.0, 6.0, 7.0)
	shape.shape = box
	shape.position.y = 3.0
	add_child(shape)

	var data: Dictionary = POWERS.get(power_id, POWERS["tree"])
	var color: Color = data["color"]
	if style == "3d":
		_build_3d(color)
	else:
		_build_2d(color)

	_label = Label3D.new()
	_label.text = "%s · [F]" % str(data["name"])
	_label.font_size = 44
	_label.outline_size = 9
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position.y = 10.8 if style == "3d" else 8.0
	add_child(_label)


func get_prompt() -> String:
	if _taken:
		return "%s（已获得）" % str(POWERS.get(power_id, {})["name"])
	return "进入 %s" % str(POWERS.get(power_id, {})["name"])


func interact() -> void:
	if _taken:
		return
	_taken = true
	var data: Dictionary = POWERS.get(power_id, POWERS["tree"])
	ForestPowers.grant(power_id)
	# 演出：殿堂光柱 + 主题符号 → 玩家身上再收束一次（分镜见美术标准 §9）
	BlessingFx.hall_power(get_parent(), global_position + Vector3(0, 0, -3.2), power_id)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and player.get_parent() != null:
		BlessingFx.hall_power(player.get_parent(), player.global_position, power_id)
	EventBus.micro_spirit_acquired.emit(str(data["power"]))
	_refresh()


# ── 2D：一整张立绘 ─────────────────────────────────────────────────────


func _build_2d(color: Color) -> void:
	_sprite = Sprite3D.new()
	var path := TEX_DIR + "hall_%s_2d.png" % power_id
	if ResourceLoader.exists(path):
		_sprite.texture = load(path)
	_sprite.pixel_size = 0.026
	_sprite.offset = Vector2(0, 128)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.cast_shadow = 0
	add_child(_sprite)
	# 门口的光（2D 版没有门网格，用一盏灯做"里面有东西"的引导）
	_glow = OmniLight3D.new()
	_glow.light_color = color
	_glow.light_energy = 1.4
	_glow.omni_range = 11.0
	_glow.position = Vector3(0, 2.4, -2.6)
	add_child(_glow)


# ── 3D：低模 + 可平铺贴图 ─────────────────────────────────────────────


func _build_3d(color: Color) -> void:
	var theme := power_id
	_add_box(Vector3(9.0, 0.6, 7.0), Vector3(0, 0.3, 0), _stone(color.darkened(0.55), null))
	_wall_mat = _stone(color.darkened(0.35), TEX_DIR + "hall_%s_wall.png" % theme)
	_wall_mat.uv1_scale = Vector3(2.0, 1.2, 1.0)
	_add_box(Vector3(7.2, 4.2, 5.2), Vector3(0, 2.7, 0), _wall_mat)

	var roof := MeshInstance3D.new()
	var pyr := CylinderMesh.new()
	pyr.top_radius = 0.0
	pyr.bottom_radius = 4.2
	pyr.height = 3.2
	pyr.radial_segments = 4
	roof.mesh = pyr
	roof.rotation.y = PI * 0.25
	roof.position = Vector3(0, 6.4, 0)
	var roof_mat := _stone(color.darkened(0.45), TEX_DIR + "hall_%s_roof.png" % theme)
	roof_mat.uv1_scale = Vector3(2.0, 2.0, 1.0)
	roof.material_override = roof_mat
	add_child(roof)

	_door_mat = _stone(color.darkened(0.1), null)
	_door_mat.emission_enabled = true
	_door_mat.emission = color
	_door_mat.emission_energy_multiplier = 1.2
	_add_box(Vector3(2.2, 2.9, 0.3), Vector3(0, 1.5, -2.75), _door_mat)

	var orn := Sprite3D.new()
	var orn_path := TEX_DIR + "hall_%s_ornament.png" % theme
	if ResourceLoader.exists(orn_path):
		orn.texture = load(orn_path)
	orn.pixel_size = 0.024
	orn.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	orn.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	orn.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	orn.cast_shadow = 0
	orn.position.y = 9.3
	add_child(orn)

	_glow = OmniLight3D.new()
	_glow.light_color = color
	_glow.light_energy = 1.4
	_glow.omni_range = 10.0
	_glow.position = Vector3(0, 3.0, -1.0)
	add_child(_glow)


func _refresh() -> void:
	if _door_mat != null:
		_door_mat.emission_energy_multiplier = 2.2
	if _wall_mat != null:
		_wall_mat.albedo_color = _wall_mat.albedo_color.lightened(0.12)
	if _glow != null:
		_glow.light_energy = 2.2
	if _sprite != null:
		_sprite.modulate = Color(1.12, 1.10, 1.04)
	if _label != null:
		_label.text = "%s（已获得）" % str(POWERS.get(power_id, {})["name"])


func _add_box(size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = at
	mi.material_override = mat
	add_child(mi)
	return mi


func _stone(tint: Color, tex_path: Variant) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.roughness = 0.92
	if tex_path != null and ResourceLoader.exists(str(tex_path)):
		m.albedo_texture = load(str(tex_path))
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.texture_repeat = true
		m.albedo_color = Color(1, 1, 1)
	else:
		m.albedo_color = tint
	return m
