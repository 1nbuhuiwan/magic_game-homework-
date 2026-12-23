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
	_check(is_equal_approx(Dimensions.hero_mage("desert").spell.damage, 13.0) and is_equal_approx(Dimensions.hero_mage("ocean").spell.damage, 14.0)
			and is_equal_approx(Dimensions.hero_mage("swamp").spell.damage, 16.0) and is_equal_approx(Dimensions.hero_mage("volcano").spell.damage, 17.0)
			and is_equal_approx(Dimensions.hero_mage("glacier").spell.damage, 14.0),
			"五位维度主角伤害上调（13 / 14 / 16 / 17 / 14）")
	var ember := load("res://resources/spells/ember_bolt.tres") as SpellData
	var gale := load("res://resources/spells/gale_bolt.tres") as SpellData
	var ice := load("res://resources/spells/ice_bolt.tres") as SpellData
	var arcane := load("res://resources/spells/magic_bolt.tres") as SpellData
	var basic := load("res://resources/spells/basic_bolt.tres") as SpellData
	_check(is_equal_approx(ember.damage, 17.0) and is_equal_approx(ice.damage, 14.0) and is_equal_approx(gale.damage, 11.0)
			and is_equal_approx(arcane.damage, 14.0) and is_equal_approx(basic.damage, 10.0),
			"森林法师元素弹 / 普攻伤害上调（17 / 14 / 11 / 14 / 10）")


func _clear_waves() -> void:
	for w in get_tree().get_nodes_in_group("ult_wave"):
		w.queue_free()


func _test_ultimates() -> void:
	var p := _ensure_dummy()
	p.global_position = Vector3.ZERO
	PlayerEffects.set_swimming(false)
	PlayerEffects.set_zone(1.0, 1.0)
	GameState.reset_all()
	Skills.reset()

	# ── 鲨鱼娘「怒海狂涛」：指向性光波（不是四周 AoE）──
	HeroStats.setup("shark")
	_check(HeroStats.has_ultimate() and HeroStats.ultimate_name() == "怒海狂涛", "鲨鱼娘有 O 大招「怒海狂涛」")
	var a := _spawn_target(Vector3(5.0, 0.0, 0.0))
	a.set("element", Elements.Kind.FIRE)              # 水克火 ×2（最近 → 光波朝 +X）
	var b := _spawn_target(Vector3(15.0, 0.0, 0.0))   # 同一条线上更远 → 光波穿透也吃
	var side := _spawn_target(Vector3(5.0, 0.0, 6.0)) # 侧边 6m → 不吃
	var behind := _spawn_target(Vector3(-8.0, 0.0, 0.0))  # 背后 → 不吃
	var beyond := _spawn_target(Vector3(29.0, 0.0, 0.0))  # 射程 24m 外 → 不吃
	_shot("oxygen", 30.0)
	_shot("ph", 20.0)
	_shot("water_temp", 50.0)
	var mana0: float = GameState.mana
	var ok := HeroStats.cast_ultimate()
	_check(ok, "鲨鱼娘 O 大招放得出来")
	_check(is_equal_approx(GameState.mana, mana0 - 15.0), "大招耗蓝 15（%.0f → %.0f）" % [mana0, GameState.mana])
	_check(is_equal_approx(HeroStats.ultimate_cooldown_left(), 20.0), "大招进 20 秒冷却（%.1f）" % HeroStats.ultimate_cooldown_left())
	_check(get_tree().get_nodes_in_group("ult_wave").size() == 1, "放出一道沿直线推进的光波")
	_check(is_equal_approx(HeroStats.value("oxygen"), 65.0) and is_equal_approx(HeroStats.value("ph"), 50.0),
			"大招把含氧量补到 65、酸碱度拉回 50（%.0f / %.0f）" % [HeroStats.value("oxygen"), HeroStats.value("ph")])
	await get_tree().create_timer(1.3).timeout
	_check(is_equal_approx(float(a.get("health")), 1000.0 - 300.0), "最近的火怪被光波克制：150×2=300（剩 %.0f）" % float(a.get("health")))
	_check(is_equal_approx(float(b.get("health")), 1000.0 - 150.0), "光波穿透：同线更远的怪也吃 150（剩 %.0f）" % float(b.get("health")))
	_check(is_equal_approx(float(side.get("health")), 1000.0), "光波带子侧边 6m 的怪不受伤（剩 %.0f）" % float(side.get("health")))
	_check(is_equal_approx(float(behind.get("health")), 1000.0), "背后的怪不受伤（剩 %.0f）" % float(behind.get("health")))
	_check(is_equal_approx(float(beyond.get("health")), 1000.0), "射程 24m 外的怪不受伤（剩 %.0f）" % float(beyond.get("health")))
	_check(get_tree().get_nodes_in_group("ult_wave").is_empty(), "光波飞到射程尽头后消失")
	# 冷却中再按无效、不耗蓝
	mana0 = GameState.mana
	_check(not HeroStats.cast_ultimate() and is_equal_approx(GameState.mana, mana0), "冷却中再按 O 不出大招、也不耗蓝")
	# 含氧量已经高于 65 时大招只补不扣
	_clear_targets()
	_clear_waves()
	await get_tree().process_frame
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
	_clear_waves()
	await get_tree().process_frame

	# ── 骷髅人「骨刺风暴」：指向性光波 ──
	_clear_targets()
	_clear_waves()
	await get_tree().process_frame
	GameState.reset_all()
	HeroStats.setup("skeleton")
	_shot("bone_density", 50.0)
	_check(HeroStats.has_ultimate() and HeroStats.ultimate_name() == "骨刺风暴", "骷髅人有 O 大招「骨刺风暴」")
	var c := _spawn_target(Vector3(4.0, 0.0, 0.0))
	var d := _spawn_target(Vector3(10.0, 0.0, 0.0))
	d.set("element", Elements.Kind.WATER)      # 风克水 ×2
	var side_c := _spawn_target(Vector3(4.0, 0.0, 7.0))
	var behind_c := _spawn_target(Vector3(-7.0, 0.0, 0.0))
	var far_c := _spawn_target(Vector3(27.0, 0.0, 0.0))
	var density0: float = HeroStats.value("bone_density")
	mana0 = GameState.mana
	ok = HeroStats.cast_ultimate()
	_check(ok, "骷髅人 O 大招放得出来")
	_check(is_equal_approx(GameState.mana, mana0 - 15.0), "骷髅人大招耗蓝 15（%.0f → %.0f）" % [mana0, GameState.mana])
	_check(get_tree().get_nodes_in_group("ult_wave").size() == 1, "骷髅人也放出一道沿直线推进的光波")
	await get_tree().create_timer(1.2).timeout
	_check(is_equal_approx(float(c.get("health")), 1000.0 - 130.0), "骨刺光波：105 + 骨密度 50×0.5 = 130 伤害（剩 %.0f）" % float(c.get("health")))
	_check(is_equal_approx(float(d.get("health")), 1000.0 - 260.0), "光波穿透且风克水：130×2=260（剩 %.0f）" % float(d.get("health")))
	_check(is_equal_approx(float(side_c.get("health")), 1000.0), "光波侧边 7m 的怪不受伤（剩 %.0f）" % float(side_c.get("health")))
	_check(is_equal_approx(float(behind_c.get("health")), 1000.0), "背后的怪不受伤（剩 %.0f）" % float(behind_c.get("health")))
	_check(is_equal_approx(float(far_c.get("health")), 1000.0), "射程 22m 外的怪不受伤（剩 %.0f）" % float(far_c.get("health")))
	var density_gain: float = HeroStats.value("bone_density") - density0
	_check(density_gain > 7.0 and density_gain < 12.0,
			"光波命中敌人后骨密度 +8（另含自然回骨；实际 +%.1f）" % density_gain)
	_check(not HeroStats.cast_ultimate(), "骷髅人大招冷却中再按无效")
	# 没打中敌人：不回骨密度（只有自然回骨 1.6/s）
	_clear_targets()
	_clear_waves()
	await get_tree().process_frame
	HeroStats.setup("skeleton")
	_shot("bone_density", 40.0)
	GameState.reset_all()
	density0 = HeroStats.value("bone_density")
	ok = HeroStats.cast_ultimate()
	await get_tree().create_timer(1.0).timeout
	var gain_miss: float = HeroStats.value("bone_density") - density0
	_check(ok and gain_miss < 5.0, "大招没打中敌人时不回骨（只涨了 %.1f，没有 +8）" % gain_miss)
	# 骨密度 100：伤害 105 + 50 = 155
	_clear_targets()
	_clear_waves()
	await get_tree().process_frame
	HeroStats.setup("skeleton")
	_shot("bone_density", 100.0)
	var e2 := _spawn_target(Vector3(3.0, 0.0, 0.0))
	GameState.reset_all()
	ok = HeroStats.cast_ultimate()
	await get_tree().create_timer(1.0).timeout
	_check(ok and is_equal_approx(float(e2.get("health")), 1000.0 - 155.0),
			"骨密度 100 时骨刺光波伤害 105+50=155（剩 %.0f）" % float(e2.get("health")))
	# 冷却走完（20s）恢复
	GameState.reset_all()
	for i in 21:
		HeroStats._process(1.0)
	_check(HeroStats.ultimate_ready(), "冷却 20 秒走完后大招就绪（剩 %.1f）" % HeroStats.ultimate_cooldown_left())
	# 非大招主角（泥人）：O 槽不是大招
	HeroStats.setup("mud")
	_check(not HeroStats.has_ultimate() and not HeroStats.cast_ultimate(), "只有鲨鱼娘 / 骷髅人有 O 大招")
	_clear_targets()
	_clear_waves()
	await get_tree().process_frame
	_dummy.queue_free()
	_dummy = null
	await get_tree().process_frame


func _bolt_count(proj: Node) -> int:
	var n := 0
	if proj != null and is_instance_valid(proj):
		for c in proj.get_children():
			if str(c.name).begins_with("MagicBolt"):
				n += 1
	return n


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
	# 只数玩家的「潮涌弹」弹体（MagicBolt）；敌人扔的石头 / 酸液也在同一个容器里，不能混进来
	var shots0: int = _bolt_count(proj)
	await get_tree().create_timer(1.2).timeout
	_check(int(caster.get("elemental_casts")) == casts0,
			"鲨鱼娘不按键不出手（1.2 秒 elemental_casts 不变：%d）" % int(caster.get("elemental_casts")))
	_check(_bolt_count(proj) == shots0, "鲨鱼娘不按键不生成己方弹体（没有自动攻击）")
	Input.action_press("elemental_attack")
	# 按下的头几帧就查（弹体飞出去打到怪会被回收；等 0.25 秒再数可能刚好已经命中消失了）
	for _i in 4:
		await get_tree().process_frame
	_check(int(caster.get("elemental_casts")) >= casts0 + 1,
			"按 J 手动打出潮涌弹（%d → %d）" % [casts0, int(caster.get("elemental_casts"))])
	_check(_bolt_count(proj) > shots0, "手动攻击生成了己方弹体（%d → %d）" % [shots0, _bolt_count(proj)])
	await get_tree().create_timer(1.0).timeout
	Input.action_release("elemental_attack")
	var held_casts: int = int(caster.get("elemental_casts"))
	_check(held_casts >= casts0 + 2, "按住 J 按冷却连发（约 1.25 秒共 %d 次）" % (held_casts - casts0))
	await get_tree().create_timer(0.9).timeout
	_check(int(caster.get("elemental_casts")) == held_casts, "松开 J 后停火（仍 %d 次）" % int(caster.get("elemental_casts")))
	await get_tree().process_frame
	holder.queue_free()
	await get_tree().process_frame
