extends Area3D
## 护法者祭坛：地图顶部两处红色结构。当前先做可交互的查看/提示，
## 后续接护法者战斗。

@export var guardian_name: String = "森林护法者"
var _used := false


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	add_to_group("interactable")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 3.0, 3.0)
	shape.shape = box
	add_child(shape)
	var mesh := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = 1.4
	cm.height = 3.2
	cm.radial_segments = 4
	mesh.mesh = cm
	mesh.position.y = 1.6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.08, 0.08)
	mat.emission_enabled = true
	mat.emission = Color(0.6, 0.05, 0.05)
	mat.emission_energy_multiplier = 0.8
	mesh.material_override = mat
	add_child(mesh)
	var label := Label3D.new()
	label.text = guardian_name
	label.font_size = 40
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position.y = 4.0
	add_child(label)


func get_prompt() -> String:
	return "查看 %s 的祭坛" % guardian_name


func interact() -> void:
	if _used:
		return
	_used = true
	EventBus.guardian_reached.emit(guardian_name)
