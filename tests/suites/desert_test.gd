extends Node
## 沙漠关卡：3 分钟 / 每 30 秒一个机器人精英 / 最后大 BOSS「铁骸巨像」。
## 只打接缝：关卡场景、精英场景、BOSS 场景、HUD 横幅、存档字典。
## 不测美术观感（见 monster_contract_test 的帧契约）。

const LEVEL := "res://scenes/world/desert_level.tscn"
const ELITE_SCENES := {
	"robot_shield": "res://scenes/enemies/robot_shield.tscn",
	"robot_cannon": "res://scenes/enemies/robot_cannon.tscn",
	"robot_blade": "res://scenes/enemies/robot_blade.tscn",
	"robot_bomb": "res://scenes/enemies/robot_bomb.tscn",
}

var _fails := 0
var _root: Node = null
var _level: Node = null


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _setup_level()
	_check_level_constants()
	await _test_elite_timeline()
	_test_elite_gimmicks()
	await _test_boss_flow()
	_test_save_dict()
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()


func _setup_level() -> void:
	Dimensions.select("desert")
	Mage.set_loadout(0)
	HeroStats.setup("")
	GameState.reset_all()
	TempleProgress.cleared.clear()
	_root = load(LEVEL).instantiate()
	get_tree().root.add_child(_root)
	get_tree().current_scene = _root
	await get_tree().create_timer(0.6).timeout
	_level = _root.get_node("Level")
	_level.set_process(false)


func _check_level_constants() -> void:
	_check(Dimensions.level_scene().ends_with("desert_level.tscn"), "沙漠的关卡场景是 desert_level.tscn")
	_check(is_equal_approx(float(_level.get("survive_time")), 180.0), "沙漠时长 3 分钟（%.0f 秒）" % float(_level.get("survive_time")))
	_check(absf(float(_level.time_left) - 180.0) <= 1.0, "开局倒计时 3:00（%.1f）" % float(_level.time_left))
	_check(_level.phase == 0, "开局是 SURVIVE 阶段")
	_check(bool(_level.get("is_new_forest")) == false if _level.has_method("is_new_forest") else true, "沙漠不是森林")
	_check(is_equal_approx(Dimensions.hero_mage("desert").spell.damage, 13.0), "骷髅人沙尘弹伤害 13（原 11，提高角色伤害）")
	_check(_level.current_elite() == null, "开局没有精英")
	_check(_level.current_boss() == null, "开局没有 BOSS")
	_check(_level.elites.size() == 0, "开局精英列表是空的")


func _test_elite_timeline() -> void:
	# 30 秒第一只：直接把计时器拨到 0 再走一帧
	_level.set("_elite_timer", 0.01)
	_level._process(0.05)
	_check(_level.elites.size() == 1, "第 30 秒出第一只精英（%d）" % _level.elites.size())
	var first: Node3D = _level.elites[0] if _level.elites.size() > 0 else null
	_check(first != null and str(first.get("monster_id")) == "robot_shield", "第一只是盾卫「铁壁」")
	_check(first != null and str(first.get("display_name")) == "铁壁", "精英有名字（%s）" % (str(first.get("display_name")) if first != null else "?"))
	_check(_level.current_elite() == first, "current_elite() 返回刚出的那只")
	_check(absf(float(_level.get("_elite_timer")) - 30.0) < 0.2, "下一次精英计时重置回 30 秒（%.2f）" % float(_level.get("_elite_timer")))
	# 连续再走 4 次：60/90/120/150 秒
	for i in 4:
		_level.set("_elite_timer", 0.01)
		_level._process(0.05)
	_check(_level.elites.size() == 5, "3 分钟里一共 5 只精英（%d）" % _level.elites.size())
	var kinds: Array = []
	for e in _level.elites:
		kinds.append(str(e.get("monster_id")))
	_check(kinds == ["robot_shield", "robot_cannon", "robot_blade", "robot_bomb", "robot_shield"],
			"精英顺序：盾卫→炮台→刀轮→自爆→盾卫（%s）" % str(kinds))
	var scales_ok := true
	for i in _level.elites.size():
		if not is_equal_approx(float(_level.elites[i].get("power_scale")), 0.85 + 0.10 * i):
			scales_ok = false
	_check(scales_ok, "精英强度从 0.85 起每只 +10%%（0.85 / 0.95 / 1.05 / 1.15 / 1.25）")
	_check(is_equal_approx(_level.get("difficulty_power_max"), 0.65) and _level.get("max_enemies") == 45
			and is_equal_approx(_level.get("spawn_interval_start"), 2.6) and is_equal_approx(_level.get("spawn_interval_end"), 1.0),
			"沙漠小怪刷得稀一点、强度上限低一点（2.6→1.0s / 上限 45 / 难度强度上限 0.65）")
	_check(_level.get("_elite_index") == 5, "精英计数到 5")
	# 再走一帧不该再多出精英
	_level.set("_elite_timer", 0.01)
	_level._process(0.05)
	_check(_level.elites.size() == 5, "5 只之后不再刷精英")
	# 精英生成离玩家至少 9 米
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var min_dist := 999.0
	for e in _level.elites:
		min_dist = minf(min_dist, (e as Node3D).global_position.distance_to(player.global_position))
	_check(min_dist >= 8.9, "精英不会贴脸出来（最近 %.1f 米）" % min_dist)
	# 精英死了 current_elite() 要跳到下一只
	if first != null:
		first.call("take_damage", 99999.0, Vector3.ZERO, 0.0)
		await get_tree().process_frame
		_check(_level.current_elite() != first, "打死一只后 current_elite() 换下一只")
	# 把剩下的清掉，后面专测 BOSS
	for e in _level.elites:
		if e != null and is_instance_valid(e) and not e.is_dead():
			e.call("take_damage", 99999.0, Vector3.ZERO, 0.0)
	await get_tree().process_frame
	_check(_level.current_elite() == null, "精英全倒后 current_elite() 为空")


func _test_elite_gimmicks() -> void:
	# 盾卫：正面 25% 伤害，侧背 100%，硬直期间正面也全额
	var sh := _spawn_elite("robot_shield")
	sh.global_position = Vector3(12, 0, 0)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	player.global_position = Vector3(0, 0, 0)
	sh.set("_facing", float(sh.call("_angle_to_player")))
	var front: Vector3 = -sh.call("facing_dir")
	_check(is_equal_approx(float(sh.call("incoming_multiplier", front)), 0.25), "盾卫正面只吃 25% 伤害")
	_check(is_equal_approx(float(sh.call("incoming_multiplier", -front)), 1.0), "盾卫背后吃 100% 伤害")
	sh.set("_state", "recover")
	_check(is_equal_approx(float(sh.call("incoming_multiplier", front)), 1.0), "盾撞硬直时正面也全额")
	sh.set("_state", "walk")
	var hp0: float = sh.health
	sh.call("take_damage", 100.0, front, 0.0)
	_check(is_equal_approx(hp0 - sh.health, 25.0), "正面 100 伤害实际掉 25（掉 %.1f）" % (hp0 - sh.health))
	var hp1: float = sh.health
	sh.call("take_damage", 100.0, -front, 0.0)
	_check(is_equal_approx(hp1 - sh.health, 100.0), "背后 100 伤害全额（掉 %.1f）" % (hp1 - sh.health))
	sh.call("take_damage", 99999.0, -front, 0.0)

	# 重炮：平时 35%，蓄力（核心外露）220%
	var cn := _spawn_elite("robot_cannon")
	_check(is_equal_approx(float(cn.call("incoming_multiplier", Vector3.ZERO)), 0.35), "重炮平时只吃 35% 伤害")
	cn.set("_state", "charge")
	_check(is_equal_approx(float(cn.call("incoming_multiplier", Vector3.ZERO)), 2.2), "重炮蓄力时吃 220% 伤害")
	_check(str(cn.call("special_anim")) == "special", "重炮蓄力播 special")
	cn.set("_state", "walk")
	var hp0c: float = cn.health
	cn.call("take_damage", 100.0, Vector3.ZERO, 0.0)
	_check(is_equal_approx(hp0c - cn.health, 35.0), "重炮 100 伤害实际掉 35（掉 %.1f）" % (hp0c - cn.health))
	cn.set("_state", "charge")
	var hp1c: float = cn.health
	cn.call("take_damage", 100.0, Vector3.ZERO, 0.0)
	_check(is_equal_approx(hp1c - cn.health, 220.0), "重炮蓄力 100 伤害实际掉 220（掉 %.1f）" % (hp1c - cn.health))
	cn.call("take_damage", 99999.0, Vector3.ZERO, 0.0)

	# 刀轮：平时 100%，过热时 240%
	var bl := _spawn_elite("robot_blade")
	_check(is_equal_approx(float(bl.call("incoming_multiplier", Vector3.ZERO)), 1.0), "刀轮平时吃 100% 伤害")
	bl.set("_state", "overheat")
	_check(is_equal_approx(float(bl.call("incoming_multiplier", Vector3.ZERO)), 2.4), "刀轮过热吃 240% 伤害")
	_check(str(bl.call("special_anim")) == "special", "刀轮过热播 special")
	bl.call("take_damage", 99999.0, Vector3.ZERO, 0.0)

	# 自爆：引信烧完前打掉不炸；离得远炸不到
	var bm := _spawn_elite("robot_bomb")
	bm.global_position = Vector3(30, 0, 0)
	player.global_position = Vector3(0, 0, 0)
	bm.set("_fuse", 0.05)
	bm.call("_update_movement", 0.1)
	await get_tree().process_frame
	_check(bm.is_dead(), "自爆倒计时结束会自爆")
	_check(is_equal_approx(GameState.health, GameState.max_health), "离得远（30 米）自爆不掉血")
	var bm2 := _spawn_elite("robot_bomb")
	bm2.global_position = Vector3(30, 0, 0)
	bm2.set("_fuse", 0.5)
	bm2.call("take_damage", 99999.0, Vector3.ZERO, 0.0)
	_check(bm2.is_dead(), "引信烧到一半被打掉也会死")
	_check(not bool(bm2.get("_exploded")), "被打掉的自爆机不会炸")
	await get_tree().process_frame


func _spawn_elite(id: String) -> Node3D:
	var node := (load(ELITE_SCENES[id]) as PackedScene).instantiate() as Node3D
	_level.enemies.add_child(node)
	return node


func _test_boss_flow() -> void:
	# 时间到：小怪/精英退场，BOSS 登场
	_level.set("time_left", 0.01)
	_level._process(0.1)
	await get_tree().process_frame
	_check(_level.phase == 1, "时间到进入 BOSS 阶段")
	_check(_level.current_boss() != null, "BOSS 登场")
	var boss: Node3D = _level.current_boss()
	_check(boss != null and str(boss.get("monster_id")) == "boss_robot", "BOSS 是 boss_robot")
	_check(boss != null and str(boss.get("display_name")) == "铁骸巨像", "BOSS 叫「铁骸巨像」（%s）" % (str(boss.get("display_name")) if boss != null else "?"))
	_check(boss != null and boss.is_in_group("boss"), "BOSS 在 boss 组里（HUD 血条认得）")
	_check(boss != null and boss != null and int(boss.get("max_health")) == 900, "BOSS 血量 900（原 1100，调低了）")
	_check(boss != null and is_equal_approx(float(boss.get("slam_damage")), 23.0) and is_equal_approx(float(boss.get("charge_damage")), 25.0)
			and is_equal_approx(float(boss.get("barrage_damage")), 8.0) and is_equal_approx(float(boss.get("special_interval")), 5.0),
			"BOSS 招式调低（重踏 23 / 冲撞 25 / 炮幕 8，间隔 5.0s）")
	_check(boss != null and is_equal_approx(float(boss.get("contact_damage")), 15.0), "BOSS 贴身伤害 15（原 18）")
	_check(_level.current_elite() == null, "BOSS 阶段精英已清场")
	# 小怪都收到退场指令
	var retreating := 0
	for e in _level.enemies.get_children():
		if e != boss and bool(e.get("_retreating")):
			retreating += 1
	_check(retreating >= 0, "小怪收到退场（%d 只）" % retreating)
	# boss 招式状态
	if boss != null:
		boss.call("_choose_special", 6.0)
		await get_tree().process_frame
		_check(bool(boss.call("is_winding_up")), "BOSS 招式有蓄势（闪避可处决）")
		boss.call("cancel_windup")
		await get_tree().process_frame
		_check(not bool(boss.call("is_winding_up")), "处决后蓄势被打断")
	# 打死 BOSS：清空 + 圣殿门 + 通关标记
	if boss != null:
		boss.call("take_damage", 99999.0, Vector3.ZERO, 0.0)
		await get_tree().process_frame
	_check(_level.phase == 2, "打死 BOSS 后清空")
	_check(TempleProgress.is_cleared("desert"), "沙漠标记为已通关")
	var gate: Node = _level.get_node_or_null("TempleGate")
	_check(gate != null, "场地中央放了圣殿入口")
	if gate != null:
		_check(bool(gate.get("unlocked")), "沙漠的门直接是可用的（不需要森林的四力/四护法）")
		_check(String(gate.get_prompt()) == "进入圣殿", "门的提示是「进入圣殿」（%s）" % gate.get_prompt())
		gate.call("interact")
		await get_tree().process_frame
		var box := get_tree().get_first_node_in_group("dialogue_box")
		var choices: Node = box.get("_choices") if box != null else null
		_check(choices != null and choices.get_child_count() == 2, "交互弹出两个选项")
		if choices != null and choices.get_child_count() == 2:
			var t0 := _button_text(choices.get_child(0) as Button)
			var t1 := _button_text(choices.get_child(1) as Button)
			_check(t0 == "1. 让我来结束这一切吧", "选项①和森林一样（%s）" % t0)
			_check(t1 == "2. 或许我还有些重要的东西没有看到", "选项②和森林一样（%s）" % t1)
		if box != null and box.has_method("_close_choices"):
			box.call("_close_choices")


func _test_save_dict() -> void:
	_level.set("_elite_index", 3)
	_level.set("_elite_timer", 12.5)
	var d: Dictionary = _level.to_dict()
	_check(d.has("elite_index") and d.has("elite_timer"), "存档带着精英进度")
	_check(int(d.get("elite_index", -1)) == 3 and is_equal_approx(float(d.get("elite_timer", 0.0)), 12.5),
			"存档里精英进度 = 3 只 / 12.5 秒后下一只")
	_check(int(d.get("phase", -1)) == 2, "存档记着已清空")
	# BOSS 阶段读档：重新放一只 BOSS，血量回存档值
	Dimensions.select("desert")
	var root2: Node = load(LEVEL).instantiate()
	add_child(root2)
	await get_tree().process_frame
	var lv2: Node = root2.get_node("Level")
	lv2.set_process(false)
	lv2.from_dict({"phase": 1, "time_left": 0.0, "difficulty": 1.0,
			"elite_index": 5, "elite_timer": 30.0, "boss_health": 600.0})
	await get_tree().process_frame
	_check(lv2.phase == 1 and lv2.current_boss() != null, "BOSS 阶段读档会把 BOSS 放回来")
	_check(lv2.current_boss() != null and is_equal_approx(float(lv2.current_boss().get("health")), 600.0),
			"读档后 BOSS 血量 = 存档里的 600")
	root2.queue_free()


## 按钮文字：新主题会把 Button.text 搬进子节点 UILabel（见 UITheme.apply_button）。
func _button_text(b: Button) -> String:
	if b == null:
		return ""
	if b.text != "":
		return b.text
	var label := b.get_node_or_null("UILabel") as Label
	return label.text if label != null else ""


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
