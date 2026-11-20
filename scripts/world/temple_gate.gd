extends Area3D
## 圣殿入口。每个维度终点都能进；本阶段先记录通关标记并提示，
## 维度能力/圣殿难度在后续阶段接。

var _used := false


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	add_to_group("interactable")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 3.0, 2.0)
	shape.shape = box
	add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(2.2, 3.4, 0.6)
	mesh.mesh = bm
	mesh.position.y = 1.7
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.86, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.86, 0.35)
	mat.emission_energy_multiplier = 0.7
	mesh.material_override = mat
	add_child(mesh)
	var label := Label3D.new()
	label.text = "圣殿 · [F]"
	label.font_size = 52
	label.outline_size = 10
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position.y = 4.2
	add_child(label)


func get_prompt() -> String:
	return "进入圣殿（本阶段先记录森林通关）"


func interact() -> void:
	if _used:
		return
	_used = true
	GameState.story_flags["forest_cleared"] = true
	EventBus.temple_reached.emit()
	SaveSystem.save_game()
