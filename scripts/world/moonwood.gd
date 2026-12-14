extends RefCounted
## 月辉林地。装饰使用独立随机流，避免改变关卡掉落、刷怪和战斗随机数。
const DIR := "res://assets/sprites/moonwood/"
const TREES := [preload(DIR + "tree0.png"), preload(DIR + "tree1.png"), preload(DIR + "tree2.png")]
const UNDER := [
	preload(DIR + "under0.png"), preload(DIR + "under1.png"), preload(DIR + "under2.png"),
]


static func paint(sprite: Sprite3D, tex: Texture2D) -> void:
	sprite.texture = tex
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.pixel_size = 0.022
	sprite.offset = Vector2(0, tex.get_height() * 0.5)


static func decorate(level: Node3D, map: RefCounted) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = map.rng_seed
	for spot in map.tree_spots:
		var pos: Vector3 = spot.pos
		if pos.distance_to(map.spawn) < 6.0 or pos.distance_to(map.goal) < 6.0:
			continue
		var t := Sprite3D.new()
		paint(t, TREES[2 if rng.randf() < 0.14 else rng.randi_range(0, 1)])
		t.position = pos
		t.pixel_size *= spot.scale
		t.visibility_range_end = 55.0
		level.add_child(t)
	# 每隔一小段在主路两侧散布小物，水面、桥和交互点留空。
	var landmarks: Array = []
	landmarks.append_array(map.halls)
	landmarks.append_array(map.spirits)
	landmarks.append_array(map.guardians)
	landmarks.append_array([map.spawn, map.goal, map.hidden])
	for cell in map.path:
		var center: Vector3 = map.cell_center(cell.x, cell.y)
		for side in [-1, 1]:
			if rng.randf() > 0.55:
				continue
			var point := center + Vector3(rng.randf_range(-0.9, 0.9), 0, side * rng.randf_range(5.2, 10.0))
			if point.x >= map.river_x0 - 2.0 and point.x <= map.river_x1 + 2.0:
				continue
			if not map.is_walkable(point) or landmarks.any(func(p: Vector3) -> bool: return p.distance_to(point) < 4.0):
				continue
			var plant := Sprite3D.new()
			paint(plant, UNDER[rng.randi_range(0, UNDER.size() - 1)])
			plant.pixel_size *= rng.randf_range(0.68, 0.90)
			plant.position = point
			plant.flip_h = rng.randf() < 0.5
			plant.visibility_range_end = 40.0
			level.add_child(plant)
