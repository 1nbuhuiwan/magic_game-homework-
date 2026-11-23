extends Node3D

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.07, 0.1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.6, 0.7)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var ground := StaticBody3D.new()
	ground.position.y = -0.5
	add_child(ground)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30, 1, 12)
	col.shape = box
	ground.add_child(col)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -35, 0)
	sun.light_energy = 1.3
	add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 3.2, 11.0)
	cam.fov = 50.0
	add_child(cam)
	cam.look_at(Vector3(0, 1.0, 0))
	var ids := ["slime", "goblin", "beast", "acid_spitter", "boss_bear", "boss_mystery"]
	var all: Array[Node3D] = []
	var x := -7.5
	for id in ids:
		var node: Node3D = load("res://scenes/enemies/%s.tscn" % id).instantiate()
		add_child(node)
		node.position = Vector3(x, 0.0, 0.0)
		all.append(node)
		x += 3.0
	await get_tree().create_timer(1.0).timeout
	for n in all:
		var s: AnimatedSprite3D = n.get_node_or_null("Sprite") as AnimatedSprite3D
		var names: Array = []
		if s != null and s.sprite_frames != null:
			names = s.sprite_frames.get_animation_names()
		print("MON ", n.name, " node=", n != null, " sprite=", s != null, " frames=", names, " anim=", s.animation if s != null else "?", " playing=", s.is_playing() if s != null else false, " visible=", s.visible if s != null else false, " pos=", s.global_position if s != null else Vector3.ZERO)
	var shot := ProjectSettings.globalize_path("user://monsters.png")
	get_viewport().get_texture().get_image().save_png(shot)
	print("SHOT " + shot)
	get_tree().quit()
