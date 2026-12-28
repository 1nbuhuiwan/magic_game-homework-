extends Node
## 弹速成长/封顶 + 高弹速防穿透 + 实际远程命中粒子接缝自测。

const BURST := preload("res://scripts/fx/hit_burst.gd")
const MAGIC_BOLT := "res://scenes/spells/magic_bolt.tscn"

var _fails := 0


class Dummy extends CharacterBody3D:
	var hit := false

	func take_damage(_amount: float, _dir: Vector3, _knockback: float, _color) -> void:
		hit = true


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_check(is_equal_approx(Progression.projectile_speed(20.0, 1), 20.0), "1 级用基础弹速 20")
	_check(Progression.projectile_speed(20.0, 10) > 20.0, "10 级弹速提升")
	_check(is_equal_approx(Progression.projectile_speed(20.0, 999), 34.0), "弹速封顶 34")
	_check(is_equal_approx(Progression.projectile_speed(24.0, 999), 34.0), "高基础也封顶 34")

	var dummy := Dummy.new()
	dummy.collision_layer = 4
	dummy.collision_mask = 0
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.5
	capsule.height = 2.0
	col.shape = capsule
	dummy.add_child(col)
	add_child(dummy)
	dummy.global_position = Vector3(0, 1, 6)
	# 新 body 的碰撞形状要过一帧才进物理空间。
	await get_tree().physics_frame
	await get_tree().physics_frame

	var proj: Area3D = load(MAGIC_BOLT).instantiate() as Area3D
	add_child(proj)
	proj.global_position = Vector3(0, 1, 0)
	proj.launch(Vector3(0, 0, 1), 10.0, 2.0, 120.0)
	proj.set_physics_process(false)
	await get_tree().physics_frame
	proj._physics_process(0.1)
	_check(dummy.hit, "120m/s 单帧 12m 仍命中（防穿透）")
	dummy.queue_free()
	await get_tree().process_frame

	await _test_enemy_hit_feedback()
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()


func _test_enemy_hit_feedback() -> void:
	_clear_fx()
	await get_tree().process_frame
	var slime := _spawn_enemy("res://scenes/enemies/slime.tscn", Vector3(0, 0, 6), 4.0)
	await _physics_frames(2)
	var none_color := BURST.element_color(Elements.Kind.NONE)

	# 无属性弹体打真实怪物：扣血 + 远程粒子；NONE 不生成旧秘法白团 HitFx
	var hp0: float = slime.health
	var bolt := _spawn_bolt(Vector3(0, 0.4, 0), Vector3(0, 0, 1), Elements.Kind.NONE)
	await get_tree().physics_frame
	bolt._physics_process(0.1)
	await get_tree().process_frame
	_check(slime.health < hp0, "无属性弹体命中真实怪物会扣血")
	var fx := _first_particle()
	_check(fx != null, "无属性弹体命中生成 hit_particles 粒子（含无属性）")
	_check(get_tree().get_nodes_in_group("hit_fx").is_empty(),
			"NONE 命中不生成旧秘法白团 HitFx")
	var slime_fx_y := 0.0
	if fx != null:
		slime_fx_y = fx.global_position.y
		_check(int(fx.get_meta("style", -1)) == BURST.STYLE_RANGED,
				"弹体命中标记为远程粒子")
		_check(int(fx.get_meta("element", -99)) == Elements.Kind.NONE,
				"无属性命中仍带 NONE 元素标记")
		var flat_dist := Vector2(fx.global_position.x - slime.global_position.x,
				fx.global_position.z - slime.global_position.z).length()
		_check(flat_dist < 0.5, "粒子落在怪物身上（水平偏差 %.2fm）" % flat_dist)
		_check(slime_fx_y > 0.35 and slime_fx_y < 0.9,
				"粒子在矮个史莱姆胸口高度（y=%.2f）" % slime_fx_y)
	await get_tree().create_timer(0.5).timeout
	_check(get_tree().get_nodes_in_group(BURST.GROUP).is_empty(),
			"命中粒子短寿命，0.5s 内自行清理")

	# 火属性弹体：新粒子带元素标记/颜色；旧 HitFx 同胸口锚点且缩到约 0.55
	_clear_fx()
	await get_tree().process_frame
	hp0 = slime.health
	bolt = _spawn_bolt(Vector3(0, 0.4, 0), Vector3(0, 0, 1), Elements.Kind.FIRE)
	await get_tree().physics_frame
	bolt._physics_process(0.1)
	await get_tree().process_frame
	fx = _first_particle()
	var old_fx := _first_in_group("hit_fx") as Node3D
	_check(fx != null and old_fx != null and slime.health < hp0,
			"火属性弹体命中真实怪物并生成新粒子与旧 HitFx")
	if fx != null:
		_check(int(fx.get_meta("element", -99)) == Elements.Kind.FIRE,
				"火弹命中粒子带火元素标记")
		var fire_color: Color = fx.get_meta("color", Color.WHITE)
		var diff := absf(fire_color.r - none_color.r) + absf(fire_color.g - none_color.g) \
				+ absf(fire_color.b - none_color.b)
		_check(diff > 0.2, "火属性碎粒颜色与无属性区分开（色差 %.2f）" % diff)
		if old_fx != null:
			_check(old_fx.global_position.distance_to(fx.global_position) < 0.05,
					"旧 HitFx 与新粒子共用同一个胸口锚点")
			var old_sprite := old_fx as AnimatedSprite3D
			var old_px := old_sprite.pixel_size if old_sprite != null else 0.0
			_check(old_px > 0.032 * 0.4 and old_px < 0.032 * 0.7,
					"旧 HitFx 缩到原尺寸约 0.55（pixel_size=%.4f）" % old_px)
	_clear_fx()
	slime.queue_free()
	await get_tree().process_frame
	await _physics_frames(2)

	# 机器人：真实弹体命中 -> 金属火花 + 碎屑 + 更高胸口位置
	var robot := _spawn_enemy("res://scenes/enemies/robot_bomb.tscn", Vector3(0, 0, 6), 4.0)
	await _physics_frames(2)
	hp0 = robot.health
	bolt = _spawn_bolt(Vector3(0, 1.0, 0), Vector3(0, 0, 1), Elements.Kind.FIRE)
	await get_tree().physics_frame
	bolt._physics_process(0.1)
	await get_tree().process_frame
	fx = _first_particle()
	_check(robot.health < hp0, "弹体命中机器人会扣血")
	_check(fx != null and bool(fx.get_meta("metal", false)),
			"机器人命中带金属火星与碎屑")
	if fx != null:
		_check(fx.global_position.y > slime_fx_y + 0.4,
				"大个机器人胸口高度随体型升高（y=%.2f）" % fx.global_position.y)
	_clear_fx()
	robot.queue_free()
	await get_tree().process_frame

	# 无效远程（打不动的剧情怪）：真的吞伤 -> 旧新两套粒子都不生成
	var mystery := _spawn_enemy("res://scenes/enemies/boss_mystery.tscn", Vector3(0, 0, 6), 4.0)
	await _physics_frames(2)
	var mystery_hp: float = mystery.health
	bolt = _spawn_bolt(Vector3(0, 1.3, 0), Vector3(0, 0, 1), Elements.Kind.FIRE)
	await get_tree().physics_frame
	bolt._physics_process(0.1)
	await get_tree().process_frame
	_check(is_equal_approx(mystery.health, mystery_hp), "无效远程命中不扣血")
	_check(get_tree().get_nodes_in_group(BURST.GROUP).is_empty(),
			"无效远程命中不生成新 hit_particles")
	_check(get_tree().get_nodes_in_group("hit_fx").is_empty(),
			"无效远程命中不生成旧 HitFx")
	mystery.queue_free()
	await get_tree().process_frame

	# 致死命中：旧 HitFx 与新粒子都仍触发；尸体再挨打两套都不再出现
	var kill_me := _spawn_enemy("res://scenes/enemies/slime.tscn", Vector3(0, 0, 6), 4.0)
	kill_me.health = 5.0
	await _physics_frames(2)
	bolt = _spawn_bolt(Vector3(0, 0.4, 0), Vector3(0, 0, 1), Elements.Kind.FIRE)
	await get_tree().physics_frame
	bolt._physics_process(0.1)
	await get_tree().process_frame
	fx = _first_particle()
	old_fx = _first_in_group("hit_fx") as Node3D
	_check(kill_me.is_dead() and fx != null and old_fx != null,
			"致死命中仍生成新粒子与旧 HitFx")
	_check(fx != null and int(fx.get_meta("style", -1)) == BURST.STYLE_RANGED,
			"致死远程命中标记为远程粒子")
	_clear_fx()
	await get_tree().process_frame
	var dead_hp: float = kill_me.health
	kill_me.call("take_hit", 10.0, Vector3.FORWARD, 0.0, null,
			BURST.STYLE_RANGED, Elements.Kind.FIRE)
	await get_tree().process_frame
	_check(is_equal_approx(kill_me.health, dead_hp) and kill_me.is_dead(),
			"尸体不再扣血")
	_check(get_tree().get_nodes_in_group(BURST.GROUP).is_empty()
			and get_tree().get_nodes_in_group("hit_fx").is_empty(),
			"尸体不再触发新粒子或旧 HitFx")
	kill_me.queue_free()
	await get_tree().process_frame

	# 普通直接 take_damage 也有通用反馈；紧接着 take_hit 不会被上一击污染
	_clear_fx()
	await get_tree().process_frame
	var meat := _spawn_enemy("res://scenes/enemies/slime.tscn", Vector3(10, 0, 10), 4.0)
	meat.health = 99999.0
	await _physics_frames(2)
	meat.take_damage(1.0, Vector3.FORWARD, 0.0)
	await get_tree().process_frame
	fx = _first_particle()
	_check(fx != null and int(fx.get_meta("style", -1)) == BURST.STYLE_GENERIC,
			"普通直接 take_damage 也有通用受击粒子")
	_check(get_tree().get_nodes_in_group("hit_fx").is_empty(),
			"普通直接 take_damage 不生成属性 HitFx")
	_clear_fx()
	await get_tree().process_frame
	meat.call("take_hit", 1.0, Vector3.RIGHT, 0.0, null,
			BURST.STYLE_MELEE, Elements.Kind.NONE)
	await get_tree().process_frame
	fx = _first_particle()
	_check(fx != null and int(fx.get_meta("style", -1)) == BURST.STYLE_MELEE,
			"紧接下一次 take_hit 使用自己的近战样式（无跨击残留）")
	_clear_fx()
	await get_tree().create_timer(0.5).timeout

	# 性能上限：同帧狂刷命中，存活粒子节点不超过封顶；随后全部清理
	for i in 60:
		meat.take_damage(1.0, Vector3.FORWARD, 0.0)
	await get_tree().process_frame
	var alive := get_tree().get_nodes_in_group(BURST.GROUP).size()
	_check(alive > 0 and alive <= BURST.MAX_ALIVE,
			"同帧多次命中粒子节点有上限（%d <= %d）" % [alive, BURST.MAX_ALIVE])
	await get_tree().create_timer(0.5).timeout
	_check(get_tree().get_nodes_in_group(BURST.GROUP).is_empty(),
			"封顶后粒子仍按寿命全部回收")
	meat.queue_free()
	await get_tree().process_frame


func _spawn_enemy(path: String, at: Vector3, fps: float) -> EnemyBase:
	var enemy := (load(path) as PackedScene).instantiate() as EnemyBase
	enemy.frame_fps = fps
	enemy.add_to_group("enemy")
	add_child(enemy)
	enemy.global_position = at
	enemy.set_physics_process(false)
	return enemy


func _spawn_bolt(origin: Vector3, dir: Vector3, element: int) -> Area3D:
	var bolt := (load(MAGIC_BOLT) as PackedScene).instantiate() as Area3D
	add_child(bolt)
	bolt.global_position = origin
	bolt.call("set_element", element)
	bolt.launch(dir, 10.0, 2.0, 120.0)
	bolt.set_physics_process(false)
	return bolt


func _first_particle() -> Node3D:
	var nodes := get_tree().get_nodes_in_group(BURST.GROUP)
	return nodes[0] as Node3D if not nodes.is_empty() else null


func _clear_particles() -> void:
	for node in get_tree().get_nodes_in_group(BURST.GROUP):
		node.queue_free()


func _clear_fx() -> void:
	for group in [BURST.GROUP, "hit_fx"]:
		for node in get_tree().get_nodes_in_group(group):
			node.queue_free()


func _first_in_group(group: String) -> Node:
	var nodes := get_tree().get_nodes_in_group(group)
	return nodes[0] if not nodes.is_empty() else null


func _physics_frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
