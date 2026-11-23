extends Node

var _shots := []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _capture("main_menu", "res://scenes/ui/main_menu.tscn", false)
	await _capture("dimension_menu", "res://scenes/ui/dimension_menu.tscn", false)
	await _capture("dialogue", "res://scenes/ui/dialogue_box.tscn", true)
	await _capture("pause", "res://scenes/ui/pause_menu.tscn", false, "pause")
	await _capture("death", "res://scenes/ui/death_screen.tscn", false, "death")
	await _capture("magic_shop", "res://scenes/ui/dialogue_box.tscn", true, "shop")
	await _capture("book", "", true, "book")
	print("PROBE DONE fails=" + str(_shots.size()))
	get_tree().quit()

func _capture(name: String, scene_path: String, canvas: bool, mode: String = "") -> void:
	var node: Node = null
	if mode == "book":
		node = load("res://scripts/ui/book_ui.gd").new()
	elif mode == "shop":
		node = load("res://scenes/ui/magic_shop.tscn").instantiate()
	else:
		node = load(scene_path).instantiate()
	add_child(node)
	await get_tree().process_frame
	await get_tree().process_frame
	if mode == "pause":
		node.open()
	elif mode == "death":
		node._on_player_died()
	elif mode == "shop":
		node.open()
	elif mode == "book":
		node.open()
	elif name == "dialogue":
		node.root.visible = true
		node.speaker_label.text = "修女"
		node.body_label.text = "欢迎来到落叶镇。愿你在这里找到自己的元素加护。"
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	var path := "user://ui_%s.png" % name
	img.save_png(ProjectSettings.globalize_path(path))
	_shots.append(name)
	print("SHOT " + ProjectSettings.globalize_path(path))
	get_tree().paused = false
	node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
