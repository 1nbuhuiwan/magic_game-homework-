extends Area3D
## 元素微精灵殿堂：F 获得对应元素的加护。
## 森林新关卡里有四个，分别对应 Mage.all 的四个元素。

@export var element_index: int = 0

var _taken := false
var _label: Label3D
var _mat: StandardMaterial3D


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	add_to_group("interactable")
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 2.0
	shape.shape = sphere
	add_child(shape)
	var data := _data()
	var color := Elements.ui_color(data.spell.element if data != null and data.spell != null else Elements.Kind.NONE)
	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.35
	cyl.bottom_radius = 1.3
	cyl.height = 2.6
	cyl.radial_segments = 6
	mesh.mesh = cyl
	mesh.position.y = 1.3
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = color.darkened(0.2)
	_mat.emission_enabled = true
	_mat.emission = color
	_mat.emission_energy_multiplier = 1.1
	mesh.material_override = _mat
	add_child(mesh)
	_label = Label3D.new()
	_label.font_size = 48
	_label.outline_size = 10
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position.y = 3.6
	add_child(_label)
	_taken = Mage.is_acquired(element_index)
	_refresh()


func _data() -> MageData:
	if element_index < 0 or element_index >= Mage.all.size():
		return null
	return Mage.all[element_index]


func _refresh() -> void:
	var data := _data()
	if data == null:
		return
	if _taken:
		_label.text = "%s · 已获得" % data.display_name
		_label.modulate = Color(0.75, 0.85, 0.75)
		_mat.emission_energy_multiplier = 0.25
	else:
		_label.text = "%s · [F] 获得加护" % data.display_name
		_label.modulate = Color.WHITE
		_mat.emission_energy_multiplier = 1.4


func get_prompt() -> String:
	var data := _data()
	if data == null:
		return "元素殿堂"
	return ("%s（已获得）" % data.display_name) if _taken else ("获得 %s 的加护" % data.display_name)


func interact() -> void:
	if _taken:
		return
	var data := _data()
	if data == null:
		return
	if Mage.acquire(element_index):
		_taken = true
		_refresh()
		EventBus.micro_spirit_acquired.emit(data.display_name)
	else:
		_taken = true
		_refresh()
		EventBus.micro_spirit_acquired.emit(data.display_name)
