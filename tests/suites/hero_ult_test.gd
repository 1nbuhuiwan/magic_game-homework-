extends Node
## 2026-12-23：鲨鱼娘改手动攻击；E 技能改到 O；鲨鱼娘 / 骷髅人的 O 大招「怒海狂涛」「骨刺风暴」。

const HudScript := preload("res://scripts/ui/hud.gd")

var _fails := 0
var _dummy: CharacterBody3D = null
var _targets: Array[Node3D] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_key_and_hud()
	await _test_ultimates()
	await _test_shark_manual()
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1


func _shot(id: String, v: float) -> void:
	HeroStats.stats[id] = v


class DummyPlayer:
	extends CharacterBody3D
	var move_speed: float = 7.0


func _ensure_dummy() -> CharacterBody3D:
	if _dummy == null or not is_instance_valid(_dummy):
		_dummy = DummyPlayer.new()
		_dummy.add_to_group("player")
		add_child(_dummy)
	return _dummy


## 血量调高的野兽当靶子（物理关掉、不动、不还手）。
func _spawn_target(pos: Vector3) -> Node3D:
	var e := load("res://scenes/enemies/beast.tscn").instantiate() as Node3D
	add_child(e)
	e.set_physics_process(false)
	e.global_position = pos
	e.set("health", 1000.0)
	_targets.append(e)
	return e


func _clear_targets() -> void:
	for t in _targets:
		if is_instance_valid(t):
			t.queue_free()
	_targets.clear()


func _test_key_and_hud() -> void:
	var keys: Array = []
	for e in InputMap.action_get_events("skill_mage"):
		if e is InputEventKey:
			keys.append(e.physical_keycode)
	_check(KEY_O in keys and not (KEY_E in keys), "原 E 技能（skill_mage）改绑到 O 键（实际 %s）" % str(keys))
	_check(str(HudScript.SKILL_KEYS[3]) == "O", "HUD 第四格按键标签 = O（%s）" % str(HudScript.SKILL_KEYS[3]))


func _test_ultimates() -> void:
	var p := _ensure_dummy()
	p.global_position = Vector3.ZERO
	PlayerEffects.set_swimming(false)
	PlayerEffects.set_zone(1.0, 1.0)
	GameState.reset_all()
	Skills.reset()

	# ── 鲨鱼娘「怒海狂涛」──
	HeroStats.setup("shark")
	_check(HeroStats.has_ultimate() and HeroStats.ultimate_name() == "怒海狂涛", "鲨鱼娘有 O 大招「怒海狂涛」")
	var a := _spawn_target(Vector3(5.0, 0.0, 0.0))
	a.set("element", Elements.Kind.FIRE)       # 水克火 ×2
	var b := _spawn_target(Vector3(-6.0, 0.0, 0.0))
	var far_a := _spawn_target(Vector3(12.0, 0.0, 0.0))
	_shot("oxygen", 30.0)
	_shot("ph", 20.0)
	_shot("water_temp", 50.0)
	var mana0: float = GameState.mana
	var ok := HeroStats.cast_ultimate()
	_check(ok, "鲨鱼娘 O 大招放得出来")
	_check(is_equal_approx(GameState.mana, mana0 - 15.0), "大招耗蓝 15（%.0f → %.0f）" % [mana0, GameState.mana])
	_check(is_equal_approx(HeroStats.ultimate_cooldown_left(), 20.0), "大招进 20 秒冷却（%.1f）" % HeroStats.ultimate_cooldown_left())
	_check(is_equal_approx(float(a.get("health")), 1000.0 - 140.0), "水属性大招克制火怪：70×2=140（剩 %.0f）" % float(a.get("health")))
	_check(is_equal_approx(float(b.get("health")), 1000.0 - 70.0), "范围内普通怪吃 70 伤害（剩 %.0f）" % float(b.get("health")))
	_check(is_equal_approx(float(far_a.get("health")), 1000.0), "半径 9m 外的敌人不受伤（剩 %.0f）" % float(far_a.get("health")))
	_check(is_equal_approx(HeroStats.value("oxygen"), 65.0) and is_equal_approx(HeroStats.value("ph"), 50.0),
			"大招把含氧量补到 65、酸碱度拉回 50（%.0f / %.0f）" % [HeroStats.value("oxygen"), HeroStats.value("ph")])
	mana0 = GameState.mana
	_check(not HeroStats.cast_ultimate() and is_equal_approx(GameState.mana, mana0), "冷却中再按 O 不出大招、也不耗蓝")
	# 含氧量已经高于 65 时大招只补不扣（不把氧拉低）
	HeroStats.setup("shark")
	_shot("oxygen", 70.0)
	GameState.reset_all()
	HeroStats.cast_ultimate()
	_check(is_equal_approx(HeroStats.value("oxygen"), 70.0), "含氧量已高于 65 时大招不会把它拉低（仍 %.0f）" % HeroStats.value("oxygen"))
	# 没蓝：放不出、也不进冷却
	HeroStats.setup("shark")
	GameState.mana = 5.0
	_check(not HeroStats.cast_ultimate(), "蓝不够时放不出大招")
	_check(is_equal_approx(HeroStats.ultimate_cooldown_left(), 0.0), "没放出来就不进冷却")
	# O 槽（Skills.MAGE）：鲨鱼娘走大招
	GameState.mana = 50.0
	var used := Skills.activate(Skills.MAGE)
	_check(used and HeroStats.ultimate_cooldown_left() > 0.0, "O 槽（Skills.MAGE）对鲨鱼娘触发的是大招")

	# ── 骷髅人「骨刺风暴」──
	_clear_targets()
	await get_tree().process_frame
	GameState.reset_all()
	HeroStats.setup("skeleton")
	_shot("bone_density", 50.0)
	_check(HeroStats.has_ultimate() and HeroStats.ultimate_name() == "骨刺风暴", "骷髅人有 O 大招「骨刺风暴」")
	var c := _spawn_target(Vector3(4.0, 0.0, 0.0))
	var d := _spawn_target(Vector3(-5.0, 0.0, 0.0))
	d.set("element", Elements.Kind.WATER)      # 风克水 ×2
	var far_c := _spawn_target(Vector3(11.0, 0.0, 0.0))
	mana0 = GameState.mana
	ok = HeroStats.cast_ultimate()
	_check(ok, "骷髅人 O 大招放得出来")
	_check(is_equal_approx(GameState.mana, mana0 - 15.0), "骷髅人大招耗蓝 15（%.0f → %.0f）" % [mana0, GameState.mana])
	_check(is_equal_approx(float(c.get("health")), 1000.0 - 65.0), "骨刺风暴：55 + 骨密度 50×0.2 = 65 伤害（剩 %.0f）" % float(c.get("health")))
	_check(is_equal_approx(float(d.get("health")), 1000.0 - 130.0), "风属性大招克制水怪：65×2=130（剩 %.0f）" % float(d.get("health")))
	_check(is_equal_approx(float(far_c.get("health")), 1000.0), "半径 8m 外的敌人不受伤（剩 %.0f）" % float(far_c.get("health")))
	_check(is_equal_approx(HeroStats.value("bone_density"), 58.0), "大招命中敌人后骨密度 +8（50 → %.1f）" % HeroStats.value("bone_density"))
	_check(not HeroStats.cast_ultimate(), "骷髅人大招冷却中再按无效")
	# 没打中敌人：不回骨密度
	_clear_targets()
	await get_tree().process_frame
	HeroStats.setup("skeleton")
	_shot("bone_density", 40.0)
	GameState.reset_all()
	ok = HeroStats.cast_ultimate()
	_check(ok and is_equal_approx(HeroStats.value("bone_density"), 40.0),
			"大招没打中敌人时骨密度不变（%.1f）" % HeroStats.value("bone_density"))
	# 骨密度 100：伤害 55 + 20 = 75
	_clear_targets()
	await get_tree().process_frame
	HeroStats.setup("skeleton")
	_shot("bone_density", 100.0)
	var e2 := _spawn_target(Vector3(3.0, 0.0, 0.0))
	GameState.reset_all()
	ok = HeroStats.cast_ultimate()
	_check(ok and is_equal_approx(float(e2.get("health")), 1000.0 - 75.0),
			"骨密度 100 时大招伤害 55+20=75（剩 %.0f）" % float(e2.get("health")))
	# 冷却走完（20s）恢复
	GameState.reset_all()
	for i in 21:
		HeroStats._process(1.0)
	_check(HeroStats.ultimate_ready(), "冷却 20 秒走完后大招就绪（剩 %.1f）" % HeroStats.ultimate_cooldown_left())
	# 非大招主角（泥人）：O 槽不是大招
	HeroStats.setup("mud")
	_check(not HeroStats.has_ultimate() and not HeroStats.cast_ultimate(), "只有鲨鱼娘 / 骷髅人有 O 大招")
	_clear_targets()
	await get_tree().process_frame
	_dummy.queue_free()
	_dummy = null
	await get_tree().process_frame


func _test_shark_manual() -> void:
	Dimensions.select("ocean")
	Mage.set_loadout(0)
	HeroStats.setup("shark")
	GameState.reset_all()
	PlayerEffects.set_swimming(false)
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	var level: Node = load("res://scenes/world/ocean_level.tscn").instantiate()
	holder.add_child(level)
	await get_tree().create_timer(0.7).timeout
	var lvl: Node = level.get_node("Level")
	lvl.set_process(false)
	var player: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	var caster: Node = player.get_node("SpellCaster")
	var proj: Node = get_tree().get_first_node_in_group("projectile_container") as Node
	var casts0: int = int(caster.get("elemental_casts"))
	var shots0: int = proj.get_child_count() if proj != null else 0
	await get_tree().create_timer(1.2).timeout
	_check(int(caster.get("elemental_casts")) == casts0,
			"鲨鱼娘不按键不出手（1.2 秒 elemental_casts 不变：%d）" % int(caster.get("elemental_casts")))
	_check((proj.get_child_count() if proj != null else 0) == shots0, "鲨鱼娘不按键不生成弹体（没有自动攻击）")
	Input.action_press("elemental_attack")
	await get_tree().create_timer(0.25).timeout
	_check(int(caster.get("elemental_casts")) >= casts0 + 1,
			"按 J 手动打出潮涌弹（%d → %d）" % [casts0, int(caster.get("elemental_casts"))])
	_check(proj == null or proj.get_child_count() > shots0, "手动攻击生成了弹体")
	await get_tree().create_timer(1.0).timeout
	Input.action_release("elemental_attack")
	var held_casts: int = int(caster.get("elemental_casts"))
	_check(held_casts >= casts0 + 2, "按住 J 按冷却连发（约 1.25 秒共 %d 次）" % (held_casts - casts0))
	await get_tree().create_timer(0.9).timeout
	_check(int(caster.get("elemental_casts")) == held_casts, "松开 J 后停火（仍 %d 次）" % int(caster.get("elemental_casts")))
	await get_tree().process_frame
	holder.queue_free()
	await get_tree().process_frame
