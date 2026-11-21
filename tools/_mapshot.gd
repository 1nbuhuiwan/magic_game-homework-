extends Node
func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	Mage.set_loadout(0)
	Dimensions.select("forest")
	HeroStats.setup("")
	GameState.reset_all()
	var forest: Node3D = load("res://scenes/forest/forest_level.tscn").instantiate() as Node3D
	add_child(forest)
	await get_tree().create_timer(0.5).timeout
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 155.0
	cam.position = Vector3(0, 90, 0)
	cam.rotation_degrees = Vector3(-90, 0, 0)
	add_child(cam)
	cam.make_current()
	await get_tree().create_timer(0.4).timeout
	var path := ProjectSettings.globalize_path("user://forest_map_ingame.png")
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT " + path)
	get_tree().quit()
