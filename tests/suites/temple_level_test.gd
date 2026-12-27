extends Node
## 圣殿元进度/难度/场景冒烟。
var _fails := 0

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	TempleProgress.reset()
	_check(TempleProgress.cleared_count() == 0, "初始无通关维度")
	# 2026-12-23：通关任意一关就解锁圣殿
	_check(not TempleProgress.temple_unlocked() and Dimensions.is_locked("temple"),
			"一关都没通关时圣殿仍锁着")
	_check(Dimensions.select("temple").is_empty(), "没通关时选不进圣殿")
	TempleProgress.mark_cleared("forest")
	_check(TempleProgress.temple_unlocked() and not Dimensions.is_locked("temple"),
			"通关 1 个维度（森林）后圣殿解锁")
	_check(not Dimensions.select("temple").is_empty() and Dimensions.current_id == "temple",
			"解锁后 Dimensions.select(\"temple\") 选得进去")
	_check(is_equal_approx(TempleProgress.clear_damage_bonus(), 0.10)
			and is_equal_approx(TempleProgress.damage_bonus(), 0.10),
			"第一关（森林）也计入：通关 1 维 +10% 主角伤害")
	Dimensions.select("forest")
	TempleProgress.mark_cleared("desert")
	_check(TempleProgress.cleared_count() == 2, "通关 2 个维度")
	_check(is_equal_approx(TempleProgress.max_health_bonus(), 20.0), "森林能力 +20 生命不变")
	_check(is_equal_approx(TempleProgress.clear_damage_bonus(), 0.20), "通关 2 维额外 +20% 主角伤害")
	_check(is_equal_approx(TempleProgress.damage_bonus(), 0.32),
			"伤害加成 = 沙漠原能力 +12% + 2 维通关 +20% = +32%")
	_check(is_equal_approx(TempleProgress.boss_power_scale(), 1.48), "2 通关时圣殿强度 1.48 不变")
	var data := TempleProgress.to_dict()
	TempleProgress.reset()
	TempleProgress.from_dict(data)
	_check(TempleProgress.cleared_count() == 2 and is_equal_approx(TempleProgress.damage_bonus(), 0.32),
			"圣殿进度与伤害加成可保存/恢复（2 通关 +32%）")
	# 重复标记 / 未知维度不叠加
	TempleProgress.mark_cleared("forest")
	TempleProgress.mark_cleared("desert")
	TempleProgress.mark_cleared("temple")
	TempleProgress.mark_cleared("unknown")
	_check(TempleProgress.cleared_count() == 2
			and is_equal_approx(TempleProgress.clear_damage_bonus(), 0.20)
			and is_equal_approx(TempleProgress.damage_bonus(), 0.32),
			"重复通关同一维度 / 未知 id 不叠加也不改伤害")
	# 六维全通：通关加成封顶 60%，与沙漠 +12% / 火山 +15% 相加 = +87%
	for id in ["ocean", "swamp", "volcano", "glacier"]:
		TempleProgress.mark_cleared(id)
	_check(TempleProgress.cleared_count() == 6, "六维全通计数 = 6")
	_check(is_equal_approx(TempleProgress.max_health_bonus(), 20.0)
			and is_equal_approx(TempleProgress.attack_speed_bonus(), 0.20)
			and is_equal_approx(TempleProgress.damage_taken_scale(), 0.88),
			"原有维度能力不受新增伤害加成影响")
	_check(is_equal_approx(TempleProgress.clear_damage_bonus(), 0.60), "6 维通关加成封顶 +60%")
	_check(is_equal_approx(TempleProgress.damage_bonus(), 0.87),
			"六维总伤害加成 = 沙漠 12% + 火山 15% + 通关 60% = +87%")
	_check(is_equal_approx(TempleProgress.boss_power_scale(), 1.0),
			"6 维通关圣殿 BOSS 强度仍为 1.0（难度不变）")
	TempleProgress.reset()
	TempleProgress.from_dict(data)
	_check(TempleProgress.cleared_count() == 2 and is_equal_approx(TempleProgress.damage_bonus(), 0.32),
			"回滚到 2 维进度后伤害加成同步回 +32%")
	TempleProgress.in_temple = false
	_check(is_equal_approx(PlayerEffects.damage_scale(), 1.0)
			and is_equal_approx(PlayerEffects.damage_taken_scale(0), 1.0),
			"圣殿外维度能力与通关伤害加成都不生效")

	Dimensions.select("forest")
	Mage.set_loadout(0)
	HeroStats.setup("")
	GameState.reset_all()
	TempleProgress.source_dimension = "forest"
	TempleProgress.in_temple = true
	var temple: Node3D = load("res://scenes/temple/temple.tscn").instantiate() as Node3D
	add_child(temple)
	await get_tree().create_timer(0.4).timeout
	_check(TempleProgress.in_temple, "圣殿场景标记 in_temple")
	_check(is_equal_approx(GameState.max_health, 120.0), "圣殿内生命上限 100+20")
	# ── 新 3D 地图：SolarNave.glb 六日大教堂 · 太阳中殿 ──
	var nave := temple.get_node_or_null("SolarNave")
	_check(nave != null, "圣殿实装新 3D 地图 SolarNave.glb")
	if nave != null:
		var meshes := nave.find_children("*", "MeshInstance3D", true, false)
		_check(meshes.size() >= 150, "3D 中殿模型完整（%d 个网格）" % meshes.size())
		var has_floor := false
		var has_rose := false
		var columns := 0
		var floor_mat: StandardMaterial3D = null
		for n in meshes:
			var mi := n as MeshInstance3D
			var nm := mi.name
			if nm == "Battle floor":
				has_floor = true
				if mi.mesh != null and mi.mesh.get_surface_count() > 0:
					floor_mat = mi.mesh.surface_get_material(0) as StandardMaterial3D
			if nm.begins_with("High sanctuary"):
				has_rose = true
			if nm.begins_with("Corinthian column"):
				columns += 1
		_check(has_floor and has_rose and columns == 14, "地面 + 玫瑰窗后墙 + 14 根立柱都在")
		_check(floor_mat != null and floor_mat.emission_texture != null
				and floor_mat.emission_texture.resource_path.ends_with("SolarNave_sun_floor.png"),
				"地面是自发光太阳罗盘贴图")
	_check(temple.get_node_or_null("Props") == null, "森林树石摆件已移除")
	_check(temple.get_node_or_null("Ground/Mesh") == null, "旧草地平面已移除（地面视觉来自 GLB）")
	var rig := temple.get_node_or_null("CameraRig") as Node3D
	_check(rig != null and is_equal_approx(float(rig.get("pitch")), -56.0)
			and is_equal_approx(float(rig.get("yaw")), 0.0)
			and is_equal_approx(float(rig.get("distance")), 31.0),
			"圣殿摄像机正对中殿轴线（pitch -56 / yaw 0 / 距离 31）")
	var walls := temple.get_node_or_null("ArenaWalls")
	_check(walls != null and walls.get_child_count() == 4, "竞技场有四面隐形墙（防止走出中殿）")
	var level: Node = temple.get_node_or_null("Level")
	_check(level != null and level.has_method("minimap_bounds")
			and (level.call("minimap_bounds") as Rect2) == Rect2(-18.0, -18.0, 36.0, 36.0),
			"小地图边界 = 36×36 中殿地面")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	_check(player != null and player.global_position.distance_to(Vector3(0.0, 0.0, 4.0)) < 0.6,
			"玩家出生在南侧地面上（0,0,4）")
	# ── 新 BOSS：六翼太阳审判者（简易机制）──
	var boss := get_tree().get_first_node_in_group("boss")
	_check(boss != null, "圣殿生成 BOSS")
	_check(boss != null and is_equal_approx(float(boss.get("power_scale")), 1.48), "BOSS 强度按通关数")
	_check(is_equal_approx(PlayerEffects.damage_scale(), 1.32),
			"圣殿伤害 = 1 + 沙漠 12% + 2 维通关 20% = +32%")
	if boss != null:
		_check(str(boss.get("monster_id")) == "boss_bear" and str(boss.get("sprite_variant")) == "temple",
				"BOSS 用 temple 变体（六翼太阳审判者逐帧美术）")
		_check(str(boss.get("display_name")) == "六翼太阳审判者", "BOSS 叫「六翼太阳审判者」")
		_check(is_equal_approx(float(boss.get("max_health")), 1500.0 * 1.48),
				"BOSS 血量 1500 × 通关强度 1.48 = 2220（%.0f）" % float(boss.get("max_health")))
		var spr := boss.get_node_or_null("Sprite") as AnimatedSprite3D
		var fr: SpriteFrames = spr.sprite_frames if spr != null else null
		_check(fr != null and fr.has_animation("special_slam") and fr.has_animation("special_roar")
				and fr.get_frame_count("special_slam") == 6 and fr.get_frame_count("special_roar") == 6,
				"帧表有砸锤(special_slam) + 咆哮(special_roar) 两套特技动画")
		_check(fr != null and fr.get_frame_texture("idle", 0).resource_path.contains("/boss_bear/temple/"),
				"帧贴图来自 boss_bear/temple 目录")
		boss.set_physics_process(false)
		_check(boss.global_position.z < -1.0 and absf(boss.global_position.x) < 2.0,
				"BOSS 从祭坛台阶前（0,0,-3.5）一带登场（现 x=%.1f z=%.1f）" % [boss.global_position.x, boss.global_position.z])
		_check(not bool(boss.call("is_winding_up")), "BOSS 开局没有在蓄势")
		boss.call("_choose_special", 4.0)
		_check(bool(boss.call("is_winding_up")), "BOSS 进入蓄势（可处决）")
		var anim := str(boss.call("special_anim"))
		_check(anim == "special_slam" or anim == "special_roar", "蓄势特技动画是砸锤或咆哮（%s）" % anim)
		boss.call("cancel_windup")
		_check(not bool(boss.call("is_winding_up")), "处决后打断蓄势")
		var p := get_tree().get_first_node_in_group("player") as Node3D
		# 圣锤砸地：圈内掉血、圈外不掉
		p.global_position = boss.global_position + Vector3(0.0, 0.0, 3.0)
		var hp0: float = GameState.health
		boss.call("_slam_impact")
		_check(GameState.health < hp0, "圣锤砸地打中圈里的玩家")
		GameState.health = GameState.max_health
		p.global_position = boss.global_position + Vector3(0.0, 0.0, 12.0)
		boss.call("_slam_impact")
		_check(is_equal_approx(GameState.health, GameState.max_health), "圣锤砸地打不到圈外的玩家")
		# 圣光震荡：伤害 + 往外推
		p.global_position = boss.global_position + Vector3(0.0, 0.0, 3.0)
		var body := p as CharacterBody3D
		if body != null:
			body.velocity = Vector3.ZERO
		hp0 = GameState.health
		boss.call("_roar_blast")
		_check(GameState.health < hp0, "圣光震荡伤到圈里的玩家")
		_check(body != null and body.velocity.z > 0.0, "圣光震荡把玩家往外推")
		GameState.health = GameState.max_health
		# 实战核对：真实按 J 发元素弹命中原生怪，伤害 = 面板 × 圣殿加成 1.32
		var target := load("res://scenes/enemies/beast.tscn").instantiate() as Node3D
		temple.add_child(target)
		target.global_position = p.global_position + Vector3(3.5, 0.0, 0.0)
		target.set_physics_process(false)
		target.set("max_health", 1000.0)
		target.set("health", 1000.0)
		target.set("contact_damage", 0.0)
		target.set("move_speed", 0.0)
		await get_tree().physics_frame
		var spell_now := Mage.active_spell()
		# 手算倍率：1 + 沙漠 12% + 2 维通关 20% = 1.32，不拿被测函数自己算期望。
		var expected_damage := spell_now.damage * 1.32 \
				* Elements.effectiveness(spell_now.element, int(target.get("element")))
		var target_hp0 := float(target.get("health"))
		Input.action_press("elemental_attack")
		await get_tree().process_frame
		await get_tree().process_frame
		Input.action_release("elemental_attack")
		await get_tree().create_timer(0.6).timeout
		var target_dealt := target_hp0 - float(target.get("health"))
		_check(is_equal_approx(PlayerEffects.zone_damage, 1.0)
				and target_dealt > 0.0 and absf(target_dealt - expected_damage) < 0.05,
				"圣殿实战 J 命中伤害吃 +32%%（实际 %.1f / 期望 %.1f）"
				% [target_dealt, expected_damage])
		# 绕过 damage_scale 的勇者爆发：用公开接口触发，伤害也应只吃一次圣殿 ×1.32。
		target.global_position = p.global_position + Vector3(3.0, 0.0, 0.0)
		var target_hp1 := float(target.get("health"))
		var hero_activated := Skills.activate(Skills.HERO)
		var hero_dealt := target_hp1 - float(target.get("health"))
		var hero_expected := Skills.HERO_DAMAGE * 1.32 \
				* Elements.effectiveness(Mage.primary_element(), int(target.get("element")))
		_check(is_equal_approx(PlayerEffects.zone_damage, 1.0)
				and hero_activated and hero_dealt > 0.0 and absf(hero_dealt - hero_expected) < 0.05,
				"圣殿实战 I 勇者爆发吃 +32%%（实际 %.1f / 期望 %.1f）"
				% [hero_dealt, hero_expected])
		target.queue_free()
		await get_tree().process_frame
		boss.take_damage(99999.0, Vector3.ZERO, 0.0, Color.WHITE)
		await get_tree().physics_frame
		_check(TempleProgress.temple_cleared, "击杀圣殿 BOSS 记录通关")
	temple.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not TempleProgress.in_temple, "离开圣殿后 in_temple 复位")
	_check(is_equal_approx(PlayerEffects.damage_scale(), 1.0),
			"离开圣殿后伤害加成失效（×1.0）")
	_check(is_equal_approx(PlayerEffects.damage_taken_scale(0), 1.0),
			"离开圣殿后基础受伤倍率为 1.0")
	var saved_progress := TempleProgress.to_dict()
	TempleProgress.from_dict(saved_progress)
	TempleProgress.source_dimension = "forest"
	var temple2: Node3D = load("res://scenes/temple/temple.tscn").instantiate() as Node3D
	add_child(temple2)
	await get_tree().create_timer(0.4).timeout
	var boss2 := get_tree().get_first_node_in_group("boss")
	_check(TempleProgress.in_temple and is_equal_approx(GameState.max_health, 120.0),
			"重开圣殿恢复 in_temple 与生命上限 120")
	_check(is_equal_approx(PlayerEffects.damage_scale(), 1.32),
			"重开圣殿恢复伤害 +32%")
	_check(boss2 != null and is_equal_approx(float(boss2.get("power_scale")), 1.48),
			"重开圣殿 BOSS 难度仍按 2 通关 = 1.48")
	temple2.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	TempleProgress.reset()
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()

func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
