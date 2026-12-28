extends Node
## 2026-12-23：鲨鱼娘改手动攻击；E 技能改到 O；五位有大招主角的 O 大招。

const HudScript := preload("res://scripts/ui/hud.gd")

var _fails := 0
var _dummy: CharacterBody3D = null
var _targets: Array[Node3D] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_key_and_hud()
	await _test_ultimates()
	await _test_temp_ultimates()
	await _test_temple_temp_ults()
	await _test_temp_hud()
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


class FacingStub:
	extends Node3D
	var _facing: Vector3 = Vector3(0.0, 0.0, -1.0)


func _ensure_dummy() -> CharacterBody3D:
	if _dummy == null or not is_instance_valid(_dummy):
		_dummy = DummyPlayer.new()
		_dummy.add_to_group("player")
		add_child(_dummy)
	return _dummy


## 血量调高的野兽当靶子（默认物理关掉、不动、不还手；physics=true 用来验击退位移）。
func _spawn_target(pos: Vector3, physics: bool = false) -> Node3D:
	var e := load("res://scenes/enemies/beast.tscn").instantiate() as Node3D
	add_child(e)
	e.set_physics_process(physics)
	e.global_position = pos
	e.set("health", 1000.0)
	if physics:
		e.set("move_speed", 0.0)
		e.set("contact_damage", 0.0)
		e.set("attack_interval", 999.0)
		if "charge_range" in e:
			e.set("charge_range", 0.0)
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


func _clear_ground_fx() -> void:
	var seen := {}
	for group in ["ult_ground_fx", "ult_fx"]:
		for n in get_tree().get_nodes_in_group(group):
			var id := n.get_instance_id()
			if seen.has(id):
				continue
			seen[id] = true
			n.queue_free()


func _polar(radius: float, degrees: float) -> Vector3:
	var a := deg_to_rad(degrees)
	return Vector3(cos(a) * radius, 0.0, sin(a) * radius)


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
	# 没有大招的主角（森林）：O 槽不是大招
	HeroStats.setup("forest")
	_check(not HeroStats.has_ultimate() and not HeroStats.cast_ultimate(), "森林没有 O 大招")
	_clear_targets()
	_clear_waves()
	await get_tree().process_frame
	_dummy.queue_free()
	_dummy = null
	await get_tree().process_frame


## 临时版三位主角（泥人 / 火焰人 / 冰人）的 O 大招：
## 范围边界、属性相克、资源（蓝/泥）、冷却、击退、演出节点清理；公开接缝走 HeroStats / Skills。
func _test_temp_ultimates() -> void:
	var p := _ensure_dummy()
	p.global_position = Vector3.ZERO
	PlayerEffects.set_swimming(false)
	PlayerEffects.set_zone(1.0, 1.0)
	TempleProgress.leave_temple()
	_clear_targets()
	_clear_waves()
	_clear_ground_fx()
	await get_tree().process_frame

	# ── 泥人「沼潮迸发」：自身 8m 水属性 110，命中至少一敌额外回泥 25（一次，封顶 100）──
	GameState.reset_all()
	HeroStats.setup("mud")
	_check(HeroStats.has_ultimate() and HeroStats.ultimate_name() == "沼潮迸发",
			"泥人有 O 大招「沼潮迸发」")
	_check(HeroStats.has_skill() and HeroStats.skill_name() == "泥沼吞噬",
			"泥人原 Q「泥沼吞噬」仍然保留")
	var fire_target := _spawn_target(_polar(7.5, 0.0))
	fire_target.set("element", Elements.Kind.FIRE)      # 水克火 ×2 → 220
	var water_target := _spawn_target(_polar(7.5, 90.0))
	water_target.set("element", Elements.Kind.WATER)    # 水打水 ×0.5 → 55
	var outside_target := _spawn_target(_polar(8.2, 0.0))
	outside_target.set("element", Elements.Kind.NONE)
	_shot("mud", 40.0)
	_shot("wet", 50.0)
	_shot("humus", 0.0)
	var mana0: float = GameState.mana
	var ok := HeroStats.cast_ultimate()
	_check(ok, "泥人 O 大招放得出来")
	_check(is_equal_approx(GameState.mana, mana0 - 15.0),
			"泥人大招耗蓝 15（%.0f → %.0f）" % [mana0, GameState.mana])
	_check(is_equal_approx(HeroStats.ultimate_cooldown_left(), 20.0),
			"泥人大招进 20 秒冷却（%.1f）" % HeroStats.ultimate_cooldown_left())
	_check(is_equal_approx(HeroStats.value("mud"), 65.0),
			"泥人大招命中两敌也只额外回泥 25 一次（40 → %.0f）" % HeroStats.value("mud"))
	_check(is_equal_approx(float(fire_target.get("health")), 1000.0 - 220.0),
			"泥人大招水克火：110×2=220（剩 %.0f）" % float(fire_target.get("health")))
	_check(is_equal_approx(float(water_target.get("health")), 1000.0 - 55.0),
			"泥人大招水打水：110×0.5=55（剩 %.0f）" % float(water_target.get("health")))
	_check(is_equal_approx(float(outside_target.get("health")), 1000.0),
			"泥人大招 8m 半径外的怪不受伤（剩 %.0f）" % float(outside_target.get("health")))
	var mud_fx := get_tree().get_nodes_in_group("ult_ground_fx")
	_check(mud_fx.size() == 1, "泥人大招生成一张贴地演出节点（%d）" % mud_fx.size())
	if mud_fx.size() == 1:
		var fx := mud_fx[0] as MeshInstance3D
		var quad := fx.mesh as QuadMesh
		var mat := fx.material_override as StandardMaterial3D
		var tex_path := ""
		if mat != null and mat.albedo_texture != null:
			tex_path = mat.albedo_texture.resource_path
		var side := 8.0 * 2.0 / 0.95
		_check(quad != null and is_equal_approx(quad.size.x, side)
				and is_equal_approx(quad.size.y, side)
				and tex_path == "res://assets/sprites/fx/ult_mud.png",
				"泥人大招贴地范围对准 8m 判定半径（边长 %.2f，贴图 %s）"
				% [quad.size.x if quad != null else -1.0, tex_path])
	# O 大招不能影响原 Q（冷却、养分、回泥都各走各的）
	_shot("humus", 50.0)
	_shot("mud", 20.0)
	GameState.mana = GameState.max_mana
	var q_ok := HeroStats.cast_mud_feast()
	_check(q_ok and HeroStats.value("mud") > 20.0,
			"泥人 O 大招不影响原 Q（Q 仍可放且回泥 %.0f）" % HeroStats.value("mud"))
	await get_tree().create_timer(0.5).timeout
	_check(get_tree().get_nodes_in_group("ult_ground_fx").is_empty(),
			"泥人大招演出短时结束后自清理")
	# 命中时回泥不溢出（封顶 100）
	_clear_targets()
	_clear_ground_fx()
	await get_tree().process_frame
	GameState.reset_all()
	HeroStats.setup("mud")
	var overflow_target := _spawn_target(Vector3(2.0, 0.0, 0.0))
	overflow_target.set("element", Elements.Kind.NONE)
	_shot("mud", 90.0)
	_shot("wet", 50.0)
	var cap_ok := HeroStats.cast_ultimate()
	_check(cap_ok and is_equal_approx(HeroStats.value("mud"), 100.0),
			"泥人大招回泥不溢出（90 + 25 封顶 100，实际 %.0f）" % HeroStats.value("mud"))
	await get_tree().create_timer(0.5).timeout
	# 没命中任何敌人：不回泥
	_clear_targets()
	await get_tree().process_frame
	GameState.reset_all()
	HeroStats.setup("mud")
	_shot("mud", 40.0)
	_shot("wet", 50.0)
	var miss_ok := HeroStats.cast_ultimate()
	_check(miss_ok and is_equal_approx(HeroStats.value("mud"), 40.0),
			"泥人大招没命中任何敌人不回泥（仍 %.0f）" % HeroStats.value("mud"))
	await get_tree().create_timer(0.5).timeout

	# ── 火焰人「熔岩扇爆」：瞄准最近敌人，前方 120°、半径 12m、火 180 带击退 ──
	_clear_targets()
	_clear_ground_fx()
	await get_tree().process_frame
	GameState.reset_all()
	HeroStats.setup("flame")
	_check(not HeroStats.active() and HeroStats.has_ultimate()
			and HeroStats.ultimate_name() == "熔岩扇爆",
			"火焰人 active=false 也有 O 大招「熔岩扇爆」")
	var anchor := _spawn_target(Vector3(3.0, 0.0, 0.0), true)   # 最近 → 锁定 +X
	anchor.set("element", Elements.Kind.ICE)                    # 火克冰 ×2 → 360
	anchor.set("knockback_resistance", 0.0)
	var angle_in := _spawn_target(_polar(11.0, 59.0))
	angle_in.set("element", Elements.Kind.FIRE)                 # 火打火 ×0.5 → 90
	var angle_out := _spawn_target(_polar(8.0, 61.0))
	angle_out.set("element", Elements.Kind.NONE)
	var behind := _spawn_target(Vector3(-5.0, 0.0, 0.0))
	behind.set("element", Elements.Kind.NONE)
	var out_range := _spawn_target(Vector3(12.2, 0.0, 0.0))
	out_range.set("element", Elements.Kind.NONE)
	var anchor_x0 := anchor.global_position.x
	mana0 = GameState.mana
	ok = HeroStats.cast_ultimate()
	_check(ok, "火焰人 O 大招放得出来")
	_check(is_equal_approx(GameState.mana, mana0 - 15.0),
			"火焰人大招耗蓝 15（%.0f → %.0f）" % [mana0, GameState.mana])
	_check(is_equal_approx(HeroStats.ultimate_cooldown_left(), 20.0),
			"火焰人大招进 20 秒冷却（%.1f）" % HeroStats.ultimate_cooldown_left())
	_check(is_equal_approx(float(anchor.get("health")), 1000.0 - 360.0),
			"熔岩扇爆火克冰：180×2=360（剩 %.0f）" % float(anchor.get("health")))
	_check(is_equal_approx(float(angle_in.get("health")), 1000.0 - 90.0),
			"扇形 59° 内命中且火打火 180×0.5=90（剩 %.0f）" % float(angle_in.get("health")))
	_check(is_equal_approx(float(angle_out.get("health")), 1000.0),
			"扇形外 61° 不命中（剩 %.0f）" % float(angle_out.get("health")))
	_check(is_equal_approx(float(behind.get("health")), 1000.0),
			"背后不命中（剩 %.0f）" % float(behind.get("health")))
	_check(is_equal_approx(float(out_range.get("health")), 1000.0),
			"半径 12m 外不命中（剩 %.0f）" % float(out_range.get("health")))
	var flame_fx := get_tree().get_nodes_in_group("ult_ground_fx")
	_check(flame_fx.size() == 1, "火焰人大招生成一张贴地演出节点（%d）" % flame_fx.size())
	if flame_fx.size() == 1:
		var fx := flame_fx[0] as MeshInstance3D
		var quad := fx.mesh as QuadMesh
		var mat := fx.material_override as StandardMaterial3D
		var tex_path := ""
		if mat != null and mat.albedo_texture != null:
			tex_path = mat.albedo_texture.resource_path
		var side := 12.0 * 2.0 / 0.95
		_check(quad != null and is_equal_approx(quad.size.x, side)
				and is_equal_approx(quad.size.y, side)
				and tex_path == "res://assets/sprites/fx/ult_flame.png",
				"火焰人贴地范围对准 12m 判定半径（边长 %.2f，贴图 %s）"
				% [quad.size.x if quad != null else -1.0, tex_path])
		_check(fx.global_transform.basis.y.normalized().dot(Vector3.RIGHT) > 0.99,
				"火焰人贴图向上（120° 扇区）对准瞄准方向 +X")
	await get_tree().create_timer(0.18).timeout
	_check(anchor.global_position.x > anchor_x0 + 0.05,
			"火焰人大招带击退（+X %.2f → %.2f）" % [anchor_x0, anchor.global_position.x])
	await get_tree().create_timer(0.35).timeout
	_check(get_tree().get_nodes_in_group("ult_ground_fx").is_empty(),
			"火焰人大招演出短时结束后自清理")

	# 无敌人时朝当前朝向（用 SpellCaster._facing），O 槽走大招，active=false 冷却照走
	_clear_targets()
	_clear_ground_fx()
	await get_tree().process_frame
	var stub := FacingStub.new()
	stub.name = "SpellCaster"
	stub._facing = Vector3(0.0, 0.0, -1.0)
	p.add_child(stub)
	GameState.reset_all()
	HeroStats.setup("flame")
	ok = Skills.activate(Skills.MAGE)
	_check(ok and HeroStats.ultimate_cooldown_left() > 0.0,
			"O 槽（Skills.MAGE）对火焰人触发大招")
	await get_tree().process_frame
	var facing_fx := get_tree().get_nodes_in_group("ult_ground_fx")
	_check(facing_fx.size() == 1
			and absf((facing_fx[0] as Node3D).global_transform.basis.y.normalized()
					.dot(Vector3(0.0, 0.0, -1.0))) > 0.99,
			"火焰人无敌人时朝当前朝向施放（-Z）")
	var flame_cd0: float = HeroStats.ultimate_cooldown_left()
	HeroStats._process(1.0)
	_check(HeroStats.ultimate_cooldown_left() < flame_cd0 - 0.9
			and HeroStats.ultimate_cooldown_left() > 0.0,
			"火焰人 active=false 时大招冷却仍在走（%.1f → %.1f）"
			% [flame_cd0, HeroStats.ultimate_cooldown_left()])
	for _i in 21:
		HeroStats._process(1.0)
	_check(HeroStats.ultimate_ready(), "火焰人 active=false 时冷却走完也恢复就绪")
	GameState.mana = GameState.max_mana
	_check(Skills.activate(Skills.MAGE), "火焰人冷却走完后 O 槽可再次释放")
	stub.queue_free()
	await get_tree().create_timer(0.5).timeout

	# ── 冰人「冰川裂锋」：UltWave 冰属性 140、长 26m、宽 5m、强击退 10 ──
	_clear_targets()
	_clear_waves()
	_clear_ground_fx()
	await get_tree().process_frame
	GameState.reset_all()
	HeroStats.setup("frost")
	_check(not HeroStats.active() and HeroStats.has_ultimate()
			and HeroStats.ultimate_name() == "冰川裂锋",
			"冰人 active=false 也有 O 大招「冰川裂锋」")
	var ice_anchor := _spawn_target(Vector3(6.0, 0.0, 0.0), true)
	ice_anchor.set("element", Elements.Kind.WIND)       # 冰克风 ×2 → 280
	ice_anchor.set("knockback_resistance", 0.0)
	var far_line := _spawn_target(Vector3(18.0, 0.0, 0.0))
	far_line.set("element", Elements.Kind.FIRE)         # 冰打火 ×0.5 → 70
	var width_in := _spawn_target(Vector3(8.0, 0.0, 2.4))
	width_in.set("element", Elements.Kind.NONE)         # 宽 5m 内（半宽 2.5m）→ 140
	var width_out := _spawn_target(Vector3(8.0, 0.0, 3.0))
	width_out.set("element", Elements.Kind.NONE)        # 宽外 → 不中
	var length_in := _spawn_target(Vector3(26.0, 0.0, 0.0))
	length_in.set("element", Elements.Kind.NONE)        # 长 26m 边界 → 140
	var beyond := _spawn_target(Vector3(26.1, 0.0, 0.0))
	beyond.set("element", Elements.Kind.NONE)           # 严格 26m 外 → 不中
	var ice_x0 := ice_anchor.global_position.x
	mana0 = GameState.mana
	ok = HeroStats.cast_ultimate()
	_check(ok, "冰人 O 大招放得出来")
	_check(is_equal_approx(GameState.mana, mana0 - 15.0),
			"冰人大招耗蓝 15（%.0f → %.0f）" % [mana0, GameState.mana])
	_check(is_equal_approx(HeroStats.ultimate_cooldown_left(), 20.0),
			"冰人大招进 20 秒冷却（%.1f）" % HeroStats.ultimate_cooldown_left())
	var frost_wave := get_tree().get_nodes_in_group("ult_wave")
	var frost_mesh: MeshInstance3D = null
	if frost_wave.size() == 1:
		for ch in frost_wave[0].get_children():
			if ch is MeshInstance3D:
				frost_mesh = ch as MeshInstance3D
				break
	var frost_tex := ""
	if frost_mesh != null:
		var mat := frost_mesh.material_override as StandardMaterial3D
		if mat != null and mat.albedo_texture != null:
			frost_tex = mat.albedo_texture.resource_path
	_check(frost_wave.size() == 1 and frost_tex == "res://assets/sprites/fx/ult_frost.png",
			"冰人沿用 UltWave 放出一道冰浪（贴图 %s）" % frost_tex)
	# 等施法按最近敌人锁定 +X 朝向后再放 1m 背后的靶，避免自动索敌改向
	await get_tree().process_frame
	var frost_behind := _spawn_target(Vector3(-1.0, 0.0, 0.0))
	frost_behind.set("element", Elements.Kind.NONE)     # 背后 1m → 严格 0~26m 不中
	await get_tree().create_timer(1.4).timeout
	_check(is_equal_approx(float(ice_anchor.get("health")), 1000.0 - 280.0),
			"冰川裂锋冰克风：140×2=280（剩 %.0f）" % float(ice_anchor.get("health")))
	_check(is_equal_approx(float(far_line.get("health")), 1000.0 - 70.0),
			"冰浪穿透且冰打火 140×0.5=70（剩 %.0f）" % float(far_line.get("health")))
	_check(is_equal_approx(float(width_in.get("health")), 1000.0 - 140.0),
			"宽 5m 内（2.4m）命中 140（剩 %.0f）" % float(width_in.get("health")))
	_check(is_equal_approx(float(width_out.get("health")), 1000.0),
			"宽 5m 外（3.0m）不命中（剩 %.0f）" % float(width_out.get("health")))
	_check(is_equal_approx(float(length_in.get("health")), 1000.0 - 140.0),
			"长 26m 边界（26m）命中 140（剩 %.0f）" % float(length_in.get("health")))
	_check(is_equal_approx(float(beyond.get("health")), 1000.0),
			"射程 26m 外（26.1m）不命中（剩 %.0f）" % float(beyond.get("health")))
	_check(is_equal_approx(float(frost_behind.get("health")), 1000.0),
			"冰浪背后不命中（剩 %.0f）" % float(frost_behind.get("health")))
	_check(ice_anchor.global_position.x > ice_x0 + 0.1,
			"冰川裂锋强击退 10（+X %.2f → %.2f）" % [ice_x0, ice_anchor.global_position.x])
	_check(get_tree().get_nodes_in_group("ult_wave").is_empty(),
			"冰浪飞到射程尽头后消失")
	var frost_cd0: float = HeroStats.ultimate_cooldown_left()
	HeroStats._process(1.0)
	_check(HeroStats.ultimate_cooldown_left() < frost_cd0 - 0.9
			and HeroStats.ultimate_cooldown_left() > 0.0,
			"冰人 active=false 时大招冷却仍在走（%.1f → %.1f）"
			% [frost_cd0, HeroStats.ultimate_cooldown_left()])
	for _i in 21:
		HeroStats._process(1.0)
	_check(HeroStats.ultimate_ready(), "冰人 active=false 时冷却走完也恢复就绪")
	_clear_targets()
	_clear_waves()
	_clear_ground_fx()
	_dummy.queue_free()
	_dummy = null
	await get_tree().process_frame


## 圣殿同样可用：三位临时版主角的 O 大招在圣殿内能放，并吃到圣殿伤害加成。
func _test_temple_temp_ults() -> void:
	var p := _ensure_dummy()
	p.global_position = Vector3.ZERO
	PlayerEffects.set_swimming(false)
	PlayerEffects.set_zone(1.0, 1.0)
	var cases := [
		{"dim": "swamp", "hero": "mud", "base": 110.0, "scale": 1.10, "wait": 0.05},
		{"dim": "volcano", "hero": "flame", "base": 180.0, "scale": 1.25, "wait": 0.05},
		{"dim": "glacier", "hero": "frost", "base": 140.0, "scale": 1.10, "wait": 1.4},
	]
	for c in cases:
		_clear_targets()
		_clear_waves()
		_clear_ground_fx()
		await get_tree().process_frame
		TempleProgress.reset()
		TempleProgress.mark_cleared(str(c["dim"]))
		TempleProgress.in_temple = true
		TempleProgress.source_dimension = str(c["dim"])
		Dimensions.select("temple")
		Mage.set_hero(Dimensions.hero_mage(str(c["dim"])))
		HeroStats.setup(str(c["hero"]))
		GameState.reset_all()
		var target := _spawn_target(Vector3(4.0, 0.0, 0.0))
		target.set("element", Elements.Kind.NONE)
		var expected_scale := float(c["scale"])
		var ok := Skills.activate(Skills.MAGE)
		if float(c["wait"]) > 0.5:
			await get_tree().create_timer(float(c["wait"])).timeout
		else:
			await get_tree().process_frame
		_check(ok and is_equal_approx(float(target.get("health")),
				1000.0 - float(c["base"]) * expected_scale),
				"圣殿内 %s O 大招可用并吃圣殿伤害加成（×%.2f，剩 %.1f）"
				% [str(c["hero"]), expected_scale, float(target.get("health"))])
	_clear_targets()
	_clear_waves()
	_clear_ground_fx()
	TempleProgress.reset()
	TempleProgress.leave_temple()
	Dimensions.current_id = "forest"
	_dummy.queue_free()
	_dummy = null
	await get_tree().process_frame


func _has_visible_texture(root: Node, path: String) -> bool:
	for child in root.get_children():
		if child is TextureRect:
			var tr := child as TextureRect
			if tr.is_visible_in_tree() and tr.texture != null \
					and tr.texture.resource_path == path:
				return true
		if _has_visible_texture(child, path):
			return true
	return false


func _visible_label_containing(root: Node, needle: String) -> String:
	for child in root.get_children():
		if child is Label:
			var lb := child as Label
			if lb.is_visible_in_tree() and lb.text.contains(needle):
				return lb.text
		var found := _visible_label_containing(child, needle)
		if found != "":
			return found
	return ""


## HUD 三者：图标（运行时 load 的新 skill_o_*）、名称、CD 提示。
func _test_temp_hud() -> void:
	var hud: CanvasLayer = load("res://scenes/ui/hud.tscn").instantiate()
	add_child(hud)
	await get_tree().process_frame
	await get_tree().process_frame
	var cases := [
		{"dim": "swamp", "hero": "mud", "name": "沼潮迸发", "spell": "泥浆弹"},
		{"dim": "volcano", "hero": "flame", "name": "熔岩扇爆", "spell": "熔火弹"},
		{"dim": "glacier", "hero": "frost", "name": "冰川裂锋", "spell": "霜锥弹"},
	]
	for c in cases:
		Dimensions.select(str(c["dim"]))
		Mage.set_hero(Dimensions.hero_mage(str(c["dim"])))
		HeroStats.setup(str(c["hero"]))
		GameState.reset_all()
		await get_tree().process_frame
		await get_tree().process_frame
		var icon_path := "res://assets/ui/astrolabe/skill_o_%s.png" % str(c["hero"])
		var key_label := hud.find_child("Key3", true, false) as Label
		var timer_label := hud.find_child("Cooldown3", true, false) as Label
		var icon_ok := ResourceLoader.exists(icon_path) \
				and _has_visible_texture(hud, icon_path)
		_check(key_label != null and key_label.is_visible_in_tree() and key_label.text == "O"
				and timer_label != null and timer_label.is_visible_in_tree()
				and timer_label.text == "" and icon_ok,
				"HUD %s O 格图标 / 按键 / 就绪（%s）"
				% [str(c["name"]), icon_path])
		var status := _visible_label_containing(hud, "O %s：" % str(c["name"]))
		var name_ok := status.contains("O %s：就绪" % str(c["name"]))
		if str(c["hero"]) == "mud":
			name_ok = name_ok and status.contains("Q 泥沼吞噬")
		else:
			name_ok = name_ok and status.contains("J %s（手动）" % str(c["spell"]))
		_check(name_ok, "HUD %s 状态行显示大招名称与操作提示（%s）"
				% [str(c["name"]), status])
		GameState.mana = GameState.max_mana
		var cast_ok := HeroStats.cast_ultimate()
		await get_tree().process_frame
		await get_tree().process_frame
		var cd_text: String = timer_label.text
		var status_cd := _visible_label_containing(hud, "O %s：" % str(c["name"]))
		_check(cast_ok and int(cd_text) > 0
				and status_cd.contains("O %s：" % str(c["name"]))
				and not status_cd.contains("O %s：就绪" % str(c["name"])),
				"HUD %s 冷却时显示秒数（%s / %s）"
				% [str(c["name"]), cd_text, status_cd])
	hud.queue_free()
	TempleProgress.leave_temple()
	Dimensions.current_id = "forest"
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
