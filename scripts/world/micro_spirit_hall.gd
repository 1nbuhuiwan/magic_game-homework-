extends Area3D
## 魔法殿堂：森林沿途四处，各给一种自然力量（树 / 河 / 动物 / 秘法）。
##
## 原文（飞书《森林.docx》）：四处魔法殿堂分别为主角提取树、河流、动物、秘法的自然力量；
## 集齐四种才能进圣殿。这里只管"进去、拿到、变样"，效果由 ForestPowers + 各系统查。

const POWERS := {
	"tree": {"name": "树之殿堂", "power": "树木的青睐", "color": Color(0.45, 0.62, 0.30)},
	"river": {"name": "河之殿堂", "power": "河流的力量", "color": Color(0.30, 0.62, 0.82)},
	"beast": {"name": "动物之殿堂", "power": "动物的伙伴", "color": Color(0.85, 0.70, 0.38)},
	"arcane": {"name": "秘法之殿堂", "power": "秘法的原卷", "color": Color(0.55, 0.42, 0.78)},
}

@export var power_id: String = "tree"

var _taken := false
var _label: Label3D
var _mat: StandardMaterial3D
var _mesh: MeshInstance3D
var _top: Node3D


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	add_to_group("interactable")
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 2.2
	shape.shape = sphere
	add_child(shape)

	var data: Dictionary = POWERS.get(power_id, POWERS["tree"])
	var color: Color = data["color"]
	_top = Node3D.new()
	add_child(_top)
	# 基座 + 殿身 + 尖顶：四座共用骨架，只换颜色和顶饰
	var base := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 2.2
	bcyl.bottom_radius = 2.6
	bcyl.height = 0.6
	bcyl.radial_segments = 8
	base.mesh = bcyl
	base.position.y = 0.3
	base.material_override = _stone(color.darkened(0.55))
	_top.add_child(base)

	_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.1
	cyl.bottom_radius = 1.9
	cyl.height = 3.2
	cyl.radial_segments = 6
	_mesh.mesh = cyl
	_mesh.position.y = 2.2
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = color.darkened(0.25)
	_mat.emission_enabled = true
	_mat.emission = color
	_mat.emission_energy_multiplier = 0.9
	_mesh.material_override = _mat
	_top.add_child(_mesh)

	var top := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.9
	cone.height = 1.8
	cone.radial_segments = 6
	top.mesh = cone
	top.position.y = 4.7
	top.material_override = _stone(color.darkened(0.35))
	_top.add_child(top)

	_label = Label3D.new()
	_label.text = "%s · [F]" % str(data["name"])
	_label.font_size = 44
	_label.outline_size = 9
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position.y = 6.2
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
	EventBus.micro_spirit_acquired.emit(str(data["power"]))
	_refresh()


## 拿到之后：殿堂整体变亮、字变成"已获得"。
func _refresh() -> void:
	if _mat != null:
		_mat.emission_energy_multiplier = 1.8
	if _label != null:
		_label.text = "%s（已获得）" % str(POWERS.get(power_id, {})["name"])


func _stone(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	return m
