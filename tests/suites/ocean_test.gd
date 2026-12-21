extends Node
## 海洋关卡：横向三段赛道（海面/浅海/深海）+ 三段推进 + 克苏鲁大章鱼。
## 只打接缝：关卡场景、赛道倍率（PlayerEffects）、海流屏障、怪不进深海、BOSS 流程、存档。

const LEVEL := "res://scenes/world/ocean_level.tscn"

var _fails := 0
var _root: Node = null
var _level: Node = null


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _setup_level()
	_check_layout()
	await _test_lanes_and_modifiers()
	await _test_waves_and_gates()
	_test_deep_clamp()
	await _test_boss()
	await _test_save()
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()


func _setup_level() -> void:
	Dimensions.select("ocean")
	Mage.set_loadout(0)
	HeroStats.setup("shark")
	GameState.reset_all()
	TempleProgress.cleared.clear()
	_root = load(LEVEL).instantiate()
	add_child(_root)
	get_tree().current_scene = _root
	await get_tree().create_timer(0.7).timeout
	_level = _root.get_node("Level")
	_level.set_process(false)


func _check_layout() -> void:
	_check(Dimensions.level_scene().ends_with("ocean_level.tscn"), "海洋的关卡场景是 ocean_level.tscn")
	_check(_level.lane_at(-12.0) == 0, "z=-12 是海面（上赛道）")
	_check(_level.lane_at(0.0) == 1, "z=0 是浅海（中赛道）")
	_check(_level.lane_at(12.0) == 2, "z=12 是深海（下赛道）")
	_check(_level.lane_at(-5.9) == 1 and _level.lane_at(6.1) == 2, "赛道边界在 z=±6")
	_check(is_equal_approx(float(_level.LANE_ATTACK[0]), 0.7), "海面攻击倍率 0.7（低）")
	_check(is_equal_approx(float(_level.LANE_ATTACK[1]), 1.2) and is_equal_approx(float(_level.LANE_ATTACK[2]), 1.2),
			"水里（浅海/深海）攻击倍率 1.2（高）")
	_check(is_equal_approx(float(_level.LANE_MOVE[2]), 0.55) and is_equal_approx(float(_level.LANE_MOVE[0]), 1.0),
			"深海移速 ×0.55，海面 ×1.0")
	_check(_level.phase == 0, "开局是推进阶段")
	_check(_level._alive_enemies() == 8, "第一段刷 8 只怪（%d）" % _level._alive_enemies())
	_check(_level._next_gate_index == 0, "开局第一道海流屏障没开")


func _test_lanes_and_modifiers() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	_check(player != null, "找得到玩家（鲨鱼娘）")
	if player == null:
		return
	# 海面
	player.global_position = Vector3(-70.0, 0.0, -12.0)
	_level._process(0.01)
	_check(_level.current_lane() == 0 and _level.current_lane_name() == "海面", "玩家站在海面赛道")
	_check(is_equal_approx(PlayerEffects.zone_damage, 0.7), "海面：攻击倍率 0.7（实际 %.2f）" % PlayerEffects.zone_damage)
	_check(is_equal_approx(PlayerEffects.damage_scale(), 0.7), "海面：damage_scale 变成 0.7（%.2f）" % PlayerEffects.damage_scale())
	# 浅海
	player.global_position = Vector3(-70.0, 0.0, 0.0)
	_level._process(0.01)
	_check(_level.current_lane() == 1 and _level.current_lane_name() == "浅海", "玩家站在浅海赛道")
	_check(is_equal_approx(PlayerEffects.zone_damage, 1.2), "浅海：攻击倍率 1.2（实际 %.2f）" % PlayerEffects.zone_damage)
	_check(is_equal_approx(PlayerEffects.zone_move, 1.0), "浅海：移速倍率 1.0")
	# 深海
	player.global_position = Vector3(-70.0, 0.0, 12.0)
	_level._process(0.01)
	_check(_level.current_lane() == 2 and _level.current_lane_name() == "深海", "玩家站在深海赛道")
	_check(is_equal_approx(PlayerEffects.zone_damage, 1.2), "深海（也是水里）：攻击倍率 1.2")
	_check(is_equal_approx(PlayerEffects.zone_move, 0.55), "深海：移速倍率 0.55（慢）")
	var txt: String = str(_level.progress_text())
	_check(txt.contains("深海") and txt.contains("第 1/3 段"), "HUD 横幅报当前赛道与段数（%s）" % txt)
	# 回到浅海准备后面的测试
	player.global_position = Vector3(-70.0, 0.0, 0.0)
	_level._process(0.01)


func _test_waves_and_gates() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	# 第一段：怪只刷在海面/浅海（z < 6）
	var bad := 0
	var in_surface := 0
	var in_shallow := 0
	for e in _level.enemies.get_children():
		if not is_instance_valid(e):
			continue
		var z: float = (e as Node3D).global_position.z
		if z > 5.5 or z < -17.5:
			bad += 1
		if z < -6.0:
			in_surface += 1
		else:
			in_shallow += 1
	_check(bad == 0, "第一段的怪都在海面/浅海（出界 %d 只）" % bad)
	_check(in_surface + in_shallow == 8, "8 只怪都记了赛道（海面 %d / 浅海 %d）" % [in_surface, in_shallow])
	# 海流屏障挡住玩家
	player.global_position = Vector3(0.0, 0.0, 0.0)
	_level._process(0.01)
	_check(is_equal_approx(player.global_position.x, -24.8), "第一道海流把玩家挡在 x=-24.8（实际 %.2f）" % player.global_position.x)
	# 清完第一段
	_kill_all()
	await get_tree().process_frame
	_level._process(0.01)
	_check(_level.section == 1, "清完第一段进入第 2 段")
	_check(_level._next_gate_index == 1, "第一道海流屏障打开")
	_check(_level._alive_enemies() == 10, "第二段刷 10 只怪（%d）" % _level._alive_enemies())
	# 第二道海流把玩家挡在 x=30 前
	player.global_position = Vector3(40.0, 0.0, 0.0)
	_level._process(0.01)
	_check(is_equal_approx(player.global_position.x, 29.2), "第二道海流把玩家挡在 x=29.2（实际 %.2f）" % player.global_position.x)
	# 清完第二段
	_kill_all()
	await get_tree().process_frame
	_level._process(0.01)
	_check(_level.section == 2, "清完第二段进入第 3 段")
	_check(_level._next_gate_index == 2, "两道海流都打开")
	_check(_level._alive_enemies() == 12, "第三段刷 12 只怪（%d）" % _level._alive_enemies())
	player.global_position = Vector3(45.0, 0.0, 0.0)
	_level._process(0.01)
	_check(is_equal_approx(player.global_position.x, 45.0), "海流全开后玩家能往右推进")
	# 每段怪更强
	var scales_ok := true
	var scaled := 0
	for e in _level.enemies.get_children():
		if e == null or not is_instance_valid(e) or not ("power_scale" in e):
			continue
		if e.has_method("is_dead") and e.is_dead():
			continue
		scaled += 1
		if not is_equal_approx(float(e.get("power_scale")), 1.4):
			scales_ok = false
	_check(scales_ok and scaled == 12, "第三段的 12 只怪强度都是 ×1.4（检查 %d 只）" % scaled)


func _kill_all() -> void:
	for e in _level.enemies.get_children():
		if e != null and is_instance_valid(e) and e.has_method("take_damage"):
			if not (e.has_method("is_dead") and e.is_dead()):
				e.call("take_damage", 99999.0, Vector3.ZERO, 0.0)


func _test_deep_clamp() -> void:
	# 拿一只普通怪放到深海，下一帧要被拦回浅海边界前
	var enemy: Node3D = null
	for e in _level.enemies.get_children():
		if e is Node3D and is_instance_valid(e) and not (e.has_method("is_dead") and e.is_dead()):
			enemy = e
			break
	if enemy == null:
		_check(false, "第三段里有可用的怪")
		return
	enemy.global_position = Vector3(20.0, 0.0, 12.0)
	_level._process(0.01)
	_check(enemy.global_position.z <= 5.4001, "普通怪不会进入深海（z=%.2f）" % enemy.global_position.z)


func _test_boss() -> void:
	_kill_all()
	await get_tree().process_frame
	_level._process(0.01)
	await get_tree().process_frame
	_check(_level.phase == 1, "清完第三段进入 BOSS 阶段")
	var boss: Node3D = _level.current_boss()
	_check(boss != null, "克苏鲁大章鱼登场")
	_check(boss != null and str(boss.get("monster_id")) == "boss_octopus", "BOSS 是 boss_octopus")
	_check(boss != null and str(boss.get("display_name")) == "克苏鲁大章鱼", "BOSS 叫「克苏鲁大章鱼」")
	_check(boss != null and boss.is_in_group("boss"), "BOSS 在 boss 组里（HUD 血条认得）")
	_check(boss != null and boss.global_position.x > 55.0, "BOSS 在场地最右端（x=%.1f）" % (boss.global_position.x if boss != null else 0.0))
	if boss == null:
		return
	boss.set_physics_process(false)
	# 招式：蓄势可以被处决打断
	_check(not bool(boss.call("is_winding_up")), "BOSS 开局没有在蓄势")
	boss.call("_choose_special", 5.0)
	_check(bool(boss.call("is_winding_up")), "BOSS 选了一招并进入蓄势")
	_check(str(boss.call("special_anim")) != "", "蓄势时有特技动画（%s）" % str(boss.call("special_anim")))
	boss.call("cancel_windup")
	_check(not bool(boss.call("is_winding_up")), "处决后蓄势被打断")
	# 墨汁弹幕：喷出 ink_count 发墨水弹
	var proj_parent := get_tree().get_first_node_in_group("projectile_container")
	var before := proj_parent.get_child_count() if proj_parent != null else 0
	boss.call("_fire_ink")
	await get_tree().process_frame
	var after := proj_parent.get_child_count() if proj_parent != null else 0
	_check(after - before == int(boss.get("ink_count")), "墨汁弹幕一次喷 6 发（%d）" % (after - before))
	# 触手砸击：玩家在目标圈里会掉血，离得远不掉
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var hp0: float = GameState.health
	boss.set("_target_pos", player.global_position)
	player.global_position = Vector3(0.0, 0.0, 0.0)
	boss.set("_target_pos", Vector3(0.0, 0.0, 0.0))
	boss.call("_tentacle_slam")
	_check(GameState.health < hp0, "触手砸击打中圈里的玩家")
	GameState.health = GameState.max_health
	hp0 = GameState.health
	boss.set("_target_pos", Vector3(5.0, 0.0, 30.0))
	boss.call("_tentacle_slam")
	_check(is_equal_approx(GameState.health, hp0), "触手砸击打不到圈外的玩家")
	# 半血二阶段
	boss.set("health", float(boss.get("max_health")) * 0.4)
	boss.call("_enter_phase_two")
	_check(bool(boss.get("_phase_two")), "半血进入二阶段")
	# 打死 BOSS → 清空 + 圣殿门
	boss.call("take_damage", 99999.0, Vector3.ZERO, 0.0)
	await get_tree().process_frame
	_check(_level.phase == 2, "打死 BOSS 后清空")
	_check(TempleProgress.is_cleared("ocean"), "海洋标记为已通关")
	var gate: Node = _level.get_node_or_null("TempleGate")
	_check(gate != null, "海洋清空后也出现圣殿之门")
	if gate != null:
		_check(bool(gate.get("unlocked")), "海洋的圣殿门直接可用")
		_check(String(gate.get_prompt()) == "进入圣殿", "海洋的门提示「进入圣殿」（%s）" % gate.get_prompt())


func _test_save() -> void:
	var d: Dictionary = _level.to_dict()
	_check(int(d.get("phase", -1)) == 2 and int(d.get("section", -1)) == 2, "存档记着清空 + 第 3 段")
	# 第三段推进中读档：回到第 2 段、重新刷第 2 段的怪、第一道海流已开
	var root2: Node = load(LEVEL).instantiate()
	add_child(root2)
	await get_tree().process_frame
	var lv2: Node = root2.get_node("Level")
	lv2.set_process(false)
	lv2.from_dict({"phase": 0, "section": 1})
	await get_tree().process_frame
	_check(lv2.section == 1 and lv2._alive_enemies() == 10,
			"推进中读档：回到第 2 段并刷 10 只（段 %d / %d 只）" % [lv2.section, lv2._alive_enemies()])
	_check(lv2._next_gate_index == 1, "推进中读档：第一道海流已开")
	root2.queue_free()
	# BOSS 阶段读档：把大章鱼放回来，血量回到存档值
	var root3: Node = load(LEVEL).instantiate()
	add_child(root3)
	await get_tree().process_frame
	var lv3: Node = root3.get_node("Level")
	lv3.set_process(false)
	lv3.from_dict({"phase": 1, "section": 2, "boss_health": 600.0})
	await get_tree().process_frame
	_check(lv3.current_boss() != null and is_equal_approx(float(lv3.current_boss().get("health")), 600.0),
			"BOSS 阶段读档：大章鱼放回来且血量 600")
	root3.queue_free()
	await get_tree().process_frame
	_check(is_equal_approx(PlayerEffects.zone_damage, 1.0), "离开海洋关卡后区域攻击倍率复位 1.0")


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
