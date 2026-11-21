extends Area3D
## 隐藏宝箱：地图左侧空地里的秘藏。当前给提示，后续接实际奖励。

var _used := false


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	add_to_group("interactable")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 2.0, 2.4)
	shape.shape = box
	add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.4, 0.9, 1.0)
	mesh.mesh = bm
	mesh.position.y = 0.45
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.65, 0.2)
	mat.emission_enabled = true
	mat.emission = Color(0.8, 0.55, 0.1)
	mat.emission_energy_multiplier = 0.5
	mesh.material_override = mat
	add_child(mesh)
	var label := Label3D.new()
	label.text = "隐藏宝箱"
	label.font_size = 36
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position.y = 2.4
	add_child(label)


func get_prompt() -> String:
	return "打开隐藏宝箱"


func interact() -> void:
	if _used:
		return
	_used = true
	EventBus.hidden_cache_found.emit("森林隐藏宝箱")
