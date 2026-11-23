extends Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var forest: Node3D = load("res://scenes/forest/forest_level.tscn").instantiate()
	add_child(forest)
	await get_tree().create_timer(0.6).timeout
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p != null:
		p.global_position = Vector3(5.0, 0.0, 5.0)
	await get_tree().create_timer(1.0).timeout
	var shot := ProjectSettings.globalize_path("user://map_edge.png")
	get_viewport().get_texture().get_image().save_png(shot)
	print("SHOT " + shot)
	get_tree().quit()
