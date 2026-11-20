extends Node
func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	TempleProgress.reset()
	TempleProgress.mark_cleared("forest")
	TempleProgress.mark_cleared("desert")
	TempleProgress.source_dimension = "forest"
	TempleProgress.in_temple = true
	Dimensions.select("forest")
	Mage.set_loadout(0)
	HeroStats.setup("")
	GameState.reset_all()
	var temple: Node3D = load("res://scenes/temple/temple.tscn").instantiate() as Node3D
	add_child(temple)
	await get_tree().create_timer(0.6).timeout
	var path := ProjectSettings.globalize_path("user://temple_new.png")
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT " + path)
	get_tree().quit()
