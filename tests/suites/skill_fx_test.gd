extends Node
## 技能特效接缝：属性弹命中 → 对应元素粒子；X/C/V 技能 → 对应施放演出。
## 规格见 docs/art/fx/技能特效美术规范.md。

var _fails := 0


class Dummy extends CharacterBody3D:
	var hit := false
	var radius := 0.5

	func take_damage(_amount: float, _dir: Vector3, _knockback: float, _color) -> void:
		hit = true


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_element_hits()
	await _test_skill_casts()
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()


func _test_element_hits() -> void:
	for pair in [[Elements.Kind.FIRE, "fire"], [Elements.Kind.ICE, "ice"],
			[Elements.Kind.DARK, "dark"], [Elements.Kind.WIND, "wind"]]:
		var kind: int = pair[0]
		var want: String = pair[1]
		_forget("hit_fx")
		await get_tree().process_frame
		await get_tree().process_frame
		var dummy := _make_dummy(Vector3(0, 1, 6))
		await get_tree().physics_frame
		await get_tree().physics_frame
		var proj: Area3D = load("res://scenes/spells/magic_bolt.tscn").instantiate() as Area3D
		add_child(proj)
		proj.global_position = Vector3(0, 1, 0)
		proj.set("element", kind)
		proj.call("set_element", kind)
		proj.launch(Vector3(0, 0, 1), 10.0, 2.0, 120.0)
		proj.set_physics_process(false)
		await get_tree().physics_frame
		proj._physics_process(0.1)
		await get_tree().process_frame
		_check(dummy.hit, "%s 弹打中了假敌人" % want)
		var fx := _first_in_group("hit_fx")
		_check(fx != null, "%s 命中后生成了粒子特效" % want)
		if fx != null:
			var tex_path := _first_frame_path(fx)
			_check(tex_path.contains(want), "%s 命中的粒子是 %s 套（%s）" % [want, want, tex_path])
		dummy.queue_free()


func _test_skill_casts() -> void:
	var player := Node3D.new()
	player.add_to_group("player")
	add_child(player)
	player.global_position = Vector3(0, 0, 0)
	Skills.reset()
	_forget("skill_fx")
	await get_tree().process_frame
	_check(Skills.activate("priest"), "牧师技能可以放")
	await _wait(0.05)
	_check(_first_in_group("skill_fx") != null, "恢复技能有施放演出")
	_check(_skill_fx_name(_last_in_group("skill_fx")) == "heal", "恢复的演出是 heal 套")
	_forget("skill_fx")
	await get_tree().process_frame
	_check(Skills.activate("warrior"), "战士技能可以放")
	await _wait(0.05)
	_check(_skill_fx_name(_last_in_group("skill_fx")) == "berserk", "狂战士的演出是 berserk 套")
	_forget("skill_fx")
	await get_tree().process_frame
	_check(Skills.activate("hero"), "勇者技能可以放")
	await _wait(0.05)
	_check(_skill_fx_name(_last_in_group("skill_fx")) == "burst", "勇者爆发的演出是 burst 套")

	# 主角绝技（I）：四个 id 都要有 6 帧素材，净化要真的播出来
	for id in ["purify", "decay", "oxygenate", "mud_feast"]:
		var frames := 0
		for i in 6:
			if ResourceLoader.exists("res://assets/sprites/fx/skills/%s_%02d.png" % [id, i]):
				frames += 1
		_check(frames == 6, "%s 演出素材有 6 帧（%d）" % [id, frames])
	_forget("skill_fx")
	await get_tree().process_frame
	player.queue_free()
	await get_tree().process_frame
	var level: Node = load("res://scenes/forest/forest_level.tscn").instantiate()
	add_child(level)
	await _wait(0.7)
	var lp: Node = level.find_child("Player", true, false)
	var caster := lp.get_node_or_null("SpellCaster") if lp != null else null
	if caster != null:
		caster.call("_purify")
		await _wait(0.05)
		_check(_skill_fx_name(_last_in_group("skill_fx")) == "purify", "森林按 I 净化有 purify 演出")
	else:
		_check(false, "找得到玩家的 SpellCaster（净化入口）")


func _make_dummy(at: Vector3) -> Dummy:
	var dummy := Dummy.new()
	dummy.collision_layer = 4
	dummy.collision_mask = 0
	dummy.add_to_group("enemy")
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.5
	capsule.height = 2.0
	col.shape = capsule
	dummy.add_child(col)
	add_child(dummy)
	dummy.global_position = at
	return dummy


func _forget(group: String) -> void:
	for n in get_tree().get_nodes_in_group(group):
		n.queue_free()


func _last_in_group(group: String) -> Node:
	var nodes := get_tree().get_nodes_in_group(group)
	return nodes[nodes.size() - 1] if not nodes.is_empty() else null


func _first_in_group(group: String) -> Node:
	var nodes := get_tree().get_nodes_in_group(group)
	return nodes[0] if not nodes.is_empty() else null


func _first_frame_path(fx: Node) -> String:
	var s := fx as AnimatedSprite3D
	if s == null or s.sprite_frames == null:
		return ""
	var tex := s.sprite_frames.get_frame_texture("default", 0)
	return tex.resource_path if tex != null else ""


func _skill_fx_name(fx: Node) -> String:
	var path := _first_frame_path(fx)
	var base := path.get_file().get_basename()   # 例如 purify_00
	return base.get_slice("_", 0) if base != "" else ""


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
