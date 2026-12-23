extends Node
## 海洋关卡（侧视 3D 版）：上=海面 / 中=浅海 / 下=深海（按世界 y 分段），
## 游泳模式（X/Y 平面、无重力）、三段推进 + 海流屏障、BOSS 克苏鲁大章鱼、存档。

const LEVEL := "res://scenes/world/ocean_level.tscn"

var _fails := 0
var _root: Node = null
var _level: Node = null


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _setup_level()
	await _test_layout_and_swim()
	await _test_bands_and_modifiers()
	await _test_enemy_swims_up()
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


func _test_layout_and_swim() -> void:
	_check(Dimensions.level_scene().ends_with("ocean_level.tscn"), "海洋的关卡场景是 ocean_level.tscn")
	_check(PlayerEffects.swimming, "海洋关卡开着游泳模式（无重力、X/Y 平面）")
	var cam: Node3D = _root.get_node("CameraRig") as Node3D
	_check(is_zero_approx(cam.rotation_degrees.y) and is_zero_approx(cam.rotation_degrees.x),
			"摄像机是正侧视（pitch 0 / yaw 0：屏幕右=+X、屏幕上=+Y）")
	_check(_root.get_node_or_null("Ground") == null, "侧视海洋没有那块贴地的平面地面")
	# 游泳移动：W 往上（+Y）、D 往右（+X）
	var player := get_tree().get_first_node_in_group("player") as Node3D
	_check(player != null and player.global_position.distance_to(Vector3(-74.0, -2.0, 0.0)) < 0.6,
			"玩家出生在左边的海面（x=-74, y=-2）")
	if player == null:
		return
	player.set("_dodge_timer", 0.0)
	player.set("velocity", Vector3.ZERO)
	player.set("_input", Vector2(0.0, -1.0))
	player.call("_apply_movement", 0.1)
	_check((player.get("velocity") as Vector3).y > 1.0, "按 W（move_up）球员往上游：velocity.y > 0（%.2f）" % (player.get("velocity") as Vector3).y)
	player.set("velocity", Vector3.ZERO)
	player.set("_input", Vector2(1.0, 0.0))
	player.call("_apply_movement", 0.1)
	_check((player.get("velocity") as Vector3).x > 1.0 and absf((player.get("velocity") as Vector3).z) < 0.001,
			"按 D 往右游，z 恒为 0")
	player.set("velocity", Vector3.ZERO)
	player.set("_input", Vector2.ZERO)
	player.global_position = Vector3(-70.0, -2.0, 0.0)


func _test_bands_and_modifiers() -> void:
	_check(_level.band_at(-2.0) == 0, "y=-2 是海面（最上面）")
	_check(_level.band_at(-6.0) == 1 and _level.band_at(-9.5) == 1, "y=-6 / -9.5 是浅海（中间）")
	_check(_level.band_at(-14.0) == 2, "y=-14 是深海（最下面）")
	_check(_level.band_at(-4.0) == 1 and _level.band_at(-10.0) == 2, "深度分界：海面/浅海 y=-4，浅海/深海 y=-10")
	_check(is_equal_approx(float(_level.BAND_ATTACK[0]), 0.7), "海面攻击倍率 0.7（低）")
	_check(is_equal_approx(float(_level.BAND_ATTACK[1]), 1.2) and is_equal_approx(float(_level.BAND_ATTACK[2]), 1.2),
			"水里（浅海/深海）攻击倍率 1.2（高）")
	_check(is_equal_approx(float(_level.BAND_MOVE[2]), 0.55) and is_equal_approx(float(_level.BAND_MOVE[1]), 1.0),
			"深海移速 ×0.55；浅海 ×1.0")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	# 海面
	player.global_position = Vector3(-70.0, -2.0, 0.0)
	_level._process(0.01)
	_check(_level.current_band() == 0 and _level.current_band_name() == "海面", "玩家在海面（上）")
	_check(is_equal_approx(PlayerEffects.zone_damage, 0.7), "海面：攻击倍率 0.7（实际 %.2f）" % PlayerEffects.zone_damage)
	_check(is_equal_approx(PlayerEffects.damage_scale(), 0.7), "海面：damage_scale 变成 0.7（%.2f）" % PlayerEffects.damage_scale())
	# 浅海
	player.global_position = Vector3(-70.0, -7.0, 0.0)
	_level._process(0.01)
	_check(_level.current_band() == 1 and _level.current_band_name() == "浅海", "玩家潜入浅海（中）")
	_check(is_equal_approx(PlayerEffects.zone_damage, 1.2), "浅海：攻击倍率 1.2（实际 %.2f）" % PlayerEffects.zone_damage)
	_check(is_equal_approx(PlayerEffects.zone_move, 1.0), "浅海：移速倍率 1.0")
	var sea_shallow: Vector2 = HeroStats._sea_position()
	_check(sea_shallow.x > 0.0 and sea_shallow.x < 1.0 and sea_shallow.y < 0.5,
			"浅海：海面补氧系数在 0~1 之间、不算深海（%.2f）" % sea_shallow.x)
	# 深海
	player.global_position = Vector3(-70.0, -14.0, 0.0)
	_level._process(0.01)
	_check(_level.current_band() == 2 and _level.current_band_name() == "深海", "玩家潜到深海（下）")
	_check(is_equal_approx(PlayerEffects.zone_damage, 1.2), "深海（也是水里）：攻击倍率 1.2")
	_check(is_equal_approx(PlayerEffects.zone_move, 0.55), "深海：移速倍率 0.55（慢）")
	var sea_deep: Vector2 = HeroStats._sea_position()
	_check(sea_deep.y > 0.5 and is_zero_approx(sea_deep.x),
			"深海：含氧规则判定为深海（海面补氧 0、不算气泡病）")
	var txt: String = str(_level.progress_text())
	_check(txt.contains("深海") and txt.contains("第 1/3 段"), "HUD 横幅报当前深度与段数（%s）" % txt)
	# 深海游得比浅海慢：同样的输入，速度上限 ×0.55
	player.set("velocity", Vector3.ZERO)
	player.set("_input", Vector2(1.0, 0.0))
	player.call("_apply_movement", 0.2)
	var deep_vx: float = absf((player.get("velocity") as Vector3).x)
	player.global_position = Vector3(-70.0, -7.0, 0.0)
	_level._process(0.01)
	player.set("velocity", Vector3.ZERO)
	player.call("_apply_movement", 0.2)
	var shallow_vx: float = absf((player.get("velocity") as Vector3).x)
	player.set("velocity", Vector3.ZERO)
	player.set("_input", Vector2.ZERO)
	_check(deep_vx > 0.1 and deep_vx < shallow_vx * 0.6,
			"深海移速上限明显低于浅海（深海 %.2f vs 浅海 %.2f）" % [deep_vx, shallow_vx])
	# 上下边界：潜不到底、也浮不出水面
	player.global_position = Vector3(-70.0, -30.0, 0.0)
	_level._process(0.01)
	_check(is_equal_approx(player.global_position.y, -17.4), "最底能潜到 y=-17.4（实际 %.2f）" % player.global_position.y)
	player.global_position = Vector3(-70.0, 4.0, 0.0)
	_level._process(0.01)
	_check(is_equal_approx(player.global_position.y, -0.4), "最上能浮到 y=-0.4（实际 %.2f）" % player.global_position.y)
	player.global_position = Vector3(-70.0, -6.0, 0.0)
	_level._process(0.01)


## 普通怪（以魔兽为例）会真的沿着 y 上下追玩家，而不是只在水平面打转。
func _test_enemy_swims_up() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	player.global_position = Vector3(-70.0, -2.0, 0.0)
	_level._process(0.01)
	var beast: Node3D = load("res://scenes/enemies/beast.tscn").instantiate() as Node3D
	_level.enemies.add_child(beast)
	beast.global_position = Vector3(-64.0, -8.0, 0.0)
	var y0: float = beast.global_position.y
	var d0: float = beast.global_position.distance_to(player.global_position)
	await get_tree().create_timer(0.8).timeout
	var y1: float = beast.global_position.y
	var d1: float = beast.global_position.distance_to(player.global_position)
	_check(y1 > y0 + 0.4, "魔兽在水里往上游着追玩家（y %.2f → %.2f）" % [y0, y1])
	_check(d1 < d0 - 0.4, "魔兽确实在接近玩家（距离 %.2f → %.2f）" % [d0, d1])
	_check(absf(beast.global_position.z) < 0.05, "魔兽始终在 z=0 的竖平面上（z=%.3f）" % beast.global_position.z)
	beast.queue_free()
	await get_tree().process_frame


func _test_waves_and_gates() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	_check(_level.phase == 0 and _level.section == 0, "开局是第 1 段推进")
	_check(is_equal_approx(Dimensions.hero_mage("ocean").spell.damage, 14.0), "鲨鱼娘潮涌弹伤害 14（原 12，提高角色伤害）")
	_check(_level._alive_enemies() == 8, "第一段刷 8 只怪（%d）" % _level._alive_enemies())
	var bad := 0
	var in_surface := 0
	var in_shallow := 0
	for e in _level.enemies.get_children():
		if not is_instance_valid(e) or not (e is Node3D):
			continue
		if e.has_method("is_dead") and e.is_dead():
			continue
		var p: Vector3 = (e as Node3D).global_position
		if p.y > -0.65 or p.y < -9.45 or absf(p.z) > 0.05:
			bad += 1
		if p.y > -4.0:
			in_surface += 1
		else:
			in_shallow += 1
	_check(bad == 0, "第一段的怪都在海面/浅海（不在深海里、也不浮出水面；出界 %d 只）" % bad)
	_check(in_surface + in_shallow == 8, "8 只怪都记了深度层（海面 %d / 浅海 %d）" % [in_surface, in_shallow])
	# 海流屏障挡住玩家
	player.global_position = Vector3(0.0, -6.0, 0.0)
	_level._process(0.01)
	_check(is_equal_approx(player.global_position.x, -24.8), "第一道海流把玩家挡在 x=-24.8（实际 %.2f）" % player.global_position.x)
	# 清完第一段
	_kill_all()
	await get_tree().process_frame
	_level._process(0.01)
	_check(_level.section == 1, "清完第一段进入第 2 段")
	_check(_level._next_gate_index == 1, "第一道海流屏障打开")
	_check(_level._alive_enemies() == 10, "第二段刷 10 只怪（%d）" % _level._alive_enemies())
	player.global_position = Vector3(40.0, -6.0, 0.0)
	_level._process(0.01)
	_check(is_equal_approx(player.global_position.x, 29.2), "第二道海流把玩家挡在 x=29.2（实际 %.2f）" % player.global_position.x)
	_kill_all()
	await get_tree().process_frame
	_level._process(0.01)
	_check(_level.section == 2, "清完第二段进入第 3 段")
	_check(_level._next_gate_index == 2, "两道海流都打开")
	_check(_level._alive_enemies() == 12, "第三段刷 12 只怪（%d）" % _level._alive_enemies())
	player.global_position = Vector3(45.0, -6.0, 0.0)
	_level._process(0.01)
	_check(is_equal_approx(player.global_position.x, 45.0), "海流全开后玩家能往右推进")
	var scales_ok := true
	var scaled := 0
	for e in _level.enemies.get_children():
		if e == null or not is_instance_valid(e) or not ("power_scale" in e):
			continue
		if e.has_method("is_dead") and e.is_dead():
			continue
		scaled += 1
		if not is_equal_approx(float(e.get("power_scale")), 1.15):
			scales_ok = false
	_check(scales_ok and scaled == 12, "第三段的 12 只怪强度都是 ×1.15（原 ×1.4；检查 %d 只）" % scaled)
	# 海洋专属外形：史莱姆 / 哥布林 / 魔兽换成 ocean 变体（果冻水母 / 珊瑚蟹 / 鮟鱇鱼）
	var variant_bad := 0
	var variant_seen := 0
	for e in _level.enemies.get_children():
		if e == null or not is_instance_valid(e):
			continue
		if e.has_method("is_dead") and e.is_dead():
			continue
		if str(e.get("monster_id")) in ["slime", "goblin", "beast"]:
			variant_seen += 1
			if str(e.get("sprite_variant")) != "ocean":
				variant_bad += 1
	_check(variant_bad == 0 and variant_seen > 0,
			"海里的水母/珊瑚蟹/鮟鱇鱼都穿 ocean 变体（检查 %d 只）" % variant_seen)


func _kill_all() -> void:
	for e in _level.enemies.get_children():
		if e != null and is_instance_valid(e) and e.has_method("take_damage"):
			if not (e.has_method("is_dead") and e.is_dead()):
				e.call("take_damage", 99999.0, Vector3.ZERO, 0.0)


func _test_deep_clamp() -> void:
	var enemy: Node3D = null
	for e in _level.enemies.get_children():
		if e is Node3D and is_instance_valid(e) and not (e.has_method("is_dead") and e.is_dead()):
			enemy = e
			break
	if enemy == null:
		_check(false, "第三段里有可用的怪")
		return
	enemy.global_position = Vector3(20.0, -15.0, 0.0)
	_level._process(0.01)
	_check(enemy.global_position.y >= -9.4001, "普通怪不会潜进深海（被拦在 y=%.2f）" % enemy.global_position.y)
	_check(absf(enemy.global_position.z) < 0.05, "普通怪被拉回 z=0 的竖平面")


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
	_check(boss != null and boss.global_position.x > 55.0 and absf(boss.global_position.y - (-5.0)) < 0.6
			and absf(boss.global_position.z) < 0.05,
			"BOSS 在最右端的浅海里（x=%.1f, y=%.1f, z=%.2f）" % [boss.global_position.x if boss != null else 0.0,
			boss.global_position.y if boss != null else 0.0, boss.global_position.z if boss != null else 0.0])
	if boss == null:
		return
	_check(int(boss.get("max_health")) == 1050 and is_equal_approx(float(boss.get("contact_damage")), 13.0),
			"章鱼 BOSS 血量 1050 / 贴身 13（原 1300 / 16）")
	_check(is_equal_approx(float(boss.get("tentacle_damage")), 22.0) and is_equal_approx(float(boss.get("ink_damage")), 7.5)
			and int(boss.get("ink_count")) == 5 and is_equal_approx(float(boss.get("whirl_damage")), 18.0)
			and is_equal_approx(float(boss.get("special_interval")), 5.2),
			"章鱼 BOSS 招式调低（触手 22 / 墨汁 7.5×5 发 / 漩涡 18，间隔 5.2s）")
	boss.set_physics_process(false)
	_check(not bool(boss.call("is_winding_up")), "BOSS 开局没有在蓄势")
	boss.call("_choose_special", 5.0)
	_check(bool(boss.call("is_winding_up")), "BOSS 选了一招并进入蓄势")
	_check(str(boss.call("special_anim")) != "", "蓄势时有特技动画（%s）" % str(boss.call("special_anim")))
	boss.call("cancel_windup")
	_check(not bool(boss.call("is_winding_up")), "处决后蓄势被打断")
	# 墨汁弹幕：扇形在 X/Y 平面里（竖直方向各发弹体 z 为 0）
	var proj_parent := get_tree().get_first_node_in_group("projectile_container")
	var before := proj_parent.get_child_count() if proj_parent != null else 0
	boss.call("_fire_ink")
	await get_tree().process_frame
	var after := proj_parent.get_child_count() if proj_parent != null else 0
	_check(after - before == int(boss.get("ink_count")), "墨汁弹幕一次喷 5 发（%d）" % (after - before))
	# 触手砸击：玩家在圈里会掉血，离得远不掉
	var player := get_tree().get_first_node_in_group("player") as Node3D
	player.global_position = Vector3(0.0, -6.0, 0.0)
	boss.set("_target_pos", Vector3(0.0, -6.0, 0.0))
	var hp0: float = GameState.health
	boss.call("_tentacle_slam")
	_check(GameState.health < hp0, "触手砸击打中圈里的玩家")
	GameState.health = GameState.max_health
	hp0 = GameState.health
	boss.set("_target_pos", Vector3(5.0, -6.0, 0.0))
	player.global_position = Vector3(0.0, -15.0, 0.0)
	boss.call("_tentacle_slam")
	_check(is_equal_approx(GameState.health, hp0), "触手砸击打不到圈外的玩家（竖直方向躲开也算）")
	# 深渊漩涡：吸人期间会被往中心拉
	boss.set("_target_pos", Vector3(0.0, -6.0, 0.0))
	player.global_position = Vector3(2.0, -6.0, 0.0)
	GameState.health = GameState.max_health
	boss.set("_state", 3)
	boss.set("_timer", 1.0)
	boss.call("_pull_player", 0.2)
	_check(player.global_position.x < 2.0 - 0.1, "漩涡把圈里的玩家往中心吸（x 2.0 → %.2f）" % player.global_position.x)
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
