extends Node
## 新森林 + K/J 冒烟测试：K 普攻无元素不推数值，J 元素攻击推数值。
const Shot := preload("res://tests/support/screenshot.gd")
var _fails := 0
var _shot := ""

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	_check(_first_key("switch_guardian") == KEY_TAB, "TAB 切换加护")
	Mage.acquire(1)
	Mage.cycle_active()
	_check(Mage.active_index == 1, "TAB 循环到第二个加护")
	_check(_first_key("skill_priest") == KEY_N, "恢复法术在 N")
	_check(_first_key("skill_warrior") == KEY_M, "力量法术在 M")
	_check(_first_key("skill_hero") == KEY_I, "原 V 技能在 I")
	Mage.set_loadout(0)
	Dimensions.select("forest")
	HeroStats.setup("")
	GameState.reset_all()
	var forest: Node3D = load("res://scenes/forest/forest_level.tscn").instantiate() as Node3D
	add_child(forest)
	await get_tree().create_timer(0.5).timeout

	var player := get_tree().get_first_node_in_group("player")
	_check(player != null, "新森林生成玩家")
	if player != null:
		var rig = player.get_node("Rig")
		_check(rig.actor_id() == "sylwen_player", "森林保留原版 Sylwen")
		rig.set_motion(1.0, true)
		_check(rig._sprite.flip_h == true, "向左移动时翻转朝左")
		rig.set_motion(1.0, false)
		_check(rig._sprite.flip_h == false, "向右移动时不翻成朝左")
	var caster = player.get_node("SpellCaster") if player != null else null
	_check(caster != null, "玩家有 SpellCaster")
	var proj := get_tree().get_first_node_in_group("projectile_container")
	_check(proj != null, "新森林有弹体容器")
	var temp0: float = Survival.get_stat("temperature").value
	var count0: int = proj.get_child_count() if proj != null else 0
	Input.action_press("scroll_cast")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("scroll_cast")
	await get_tree().physics_frame
	_check(proj.get_child_count() > count0, "K 普攻生成弹体")
	_check(is_equal_approx(Survival.get_stat("temperature").value, temp0), "K 普攻不推温度")

	var temp1: float = Survival.get_stat("temperature").value
	var count1: int = proj.get_child_count()
	Input.action_press("elemental_attack")
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release("elemental_attack")
	await get_tree().physics_frame
	_check(proj.get_child_count() > count1, "J 元素攻击生成弹体")
	_check(not is_equal_approx(Survival.get_stat("temperature").value, temp1), "J 元素攻击推温度")

	var casts0: int = caster.basic_casts
	Input.action_press("scroll_cast")
	await get_tree().create_timer(1.4).timeout
	Input.action_release("scroll_cast")
	await get_tree().physics_frame
	_check(caster.basic_casts - casts0 >= 2, "K 长按自动普攻至少 2 次")

	var ecasts0: int = caster.elemental_casts
	Input.action_press("elemental_attack")
	await get_tree().create_timer(1.4).timeout
	Input.action_release("elemental_attack")
	await get_tree().physics_frame
	_check(caster.elemental_casts - ecasts0 >= 2, "J 长按自动元素攻击至少 2 次")

	_shot = ProjectSettings.globalize_path("user://forest_new.png")
	Shot.shot(self, _shot)
	print("SHOT " + _shot)

	# 刷怪落点：不许落在河里（2026-11-25 用户报“有时怪会刷在河里”）——
	# 河道有挡墙，怪刷进水里就卡在那儿出不来。
	var lvl = forest.get_node_or_null("Level")
	_check(lvl != null, "森林有 Level 节点")
	if lvl != null:
		var ground := lvl.get_node("Ground") as MeshInstance3D
		var mat := ground.material_override as ShaderMaterial
		var folder := "res://assets/sprites/moonwood/"
		_check(mat.get_shader_parameter("grass_tex").resource_path == folder + "grass.png"
				and mat.get_shader_parameter("dirt_tex").resource_path == folder + "trail.png",
				"森林地面使用新草地与土路")
		var trees := 0
		var plants := 0
		for child in lvl.get_children():
			if child is Sprite3D and child.texture:
				var path: String = child.texture.resource_path
				if path.begins_with(folder + "tree"):
					trees += 1
				if path.begins_with(folder + "under"):
					plants += 1
		_check(trees > 0 and plants > 0, "森林生成新树和路边草簇")
		var bad_spots := 0
		var holder0 = lvl.get_node_or_null("Enemies")
		if holder0 != null:
			var originals := {}
			for e in holder0.get_children():
				var tex: Texture2D = e.get_node("Sprite").sprite_frames.get_frame_texture("idle", 0)
				if tex.resource_path == "res://assets/sprites/monsters/%s/idle_00.png" % e.monster_id:
					originals[e.monster_id] = true
				# 只看脚下这一格：怪追人时会贴着河岸站，那是正常的
				if not lvl.is_passable((e as Node3D).position):
					bad_spots += 1
			_check(originals.size() == 3, "三种森林普通怪保留原版逐帧素材")
		_check(holder0 != null and holder0.get_child_count() >= 8,
				"开局就撒了一批怪（实际 %d 只）" % (holder0.get_child_count() if holder0 else 0))
		_check(bad_spots == 0, "开局的怪都站在能站的地方（踩水里 %d 只）" % bad_spots)
		var water_hits := 0
		var too_close := 0
		for i in 200:
			var q: Vector3 = lvl._pick_spawn_point()
			if not lvl.is_walkable(q):
				water_hits += 1
			if q.distance_to(player.global_position) < 12.0:
				too_close += 1
		_check(water_hits == 0, "随机落点 200 次没落进河里（水里 %d 次）" % water_hits)
		_check(too_close == 0, "随机落点都离主角 ≥12m（太近 %d 次）" % too_close)
		var holder = lvl.get_node_or_null("Enemies")
		var in_water := 0
		if holder != null:
			for i in 40:
				lvl._spawn_one()
				var e: Node3D = holder.get_child(holder.get_child_count() - 1)
				if not lvl.is_walkable(e.position):
					in_water += 1
		_check(holder != null and in_water == 0,
				"真刷 40 只，没有一只落在河里（水里 %d 只）" % in_water)
		# 桥面/河面画在地面着色器上，不能再用 3D 薄板：
		# 薄板（桥顶 0.10）会把站在桥上的人脚下那截挡掉（用户 2026-11-25 报的穿模）。
		var slabs := 0
		for c in lvl.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh:
				slabs += 1
		_check(slabs == 0, "森林里没有 3D 河/桥薄板（实际 %d 块）" % slabs)
		var ground_mi = lvl.get_node_or_null("Ground") as MeshInstance3D
		var gmat: ShaderMaterial = null
		if ground_mi != null:
			gmat = ground_mi.material_override as ShaderMaterial
		_check(gmat != null and gmat.get_shader_parameter("map_mask") != null,
				"地面着色器收到了随机生成的遮罩")
		_check(lvl.map != null and lvl.map.mask != null and lvl.map.mask.get_width() > 64,
				"遮罩尺寸合理（%s）" % (str(lvl.map.mask.get_size()) if lvl.map and lvl.map.mask else "无"))
		# 兜底捞人：手动把一只怪丢进河里，跑 2 帧真 _process，它应该被捞回岸上
		var water_pos: Variant = _find_water(lvl)
		_check(water_pos != null, "地图里找得到一格水")
		if holder != null and holder.get_child_count() > 0 and water_pos != null:
			var stuck: Node3D = holder.get_child(0)
			stuck.position = water_pos
			_check(not lvl.is_passable(stuck.position), "手动丢进河里的那只确实在水里")
			lvl._rescue_cd = 0.0
			await get_tree().process_frame
			await get_tree().process_frame
			_check(lvl.is_walkable(stuck.position),
					"站在水里的怪会被自动捞回岸上（现在 %s）" % str(stuck.position))

	# 小地图回归（2026-11-25 用户报“下半透明/纯黑”）：相机必须始终待在地图矩形里。
	var hud = forest.get_node_or_null("HUD")
	var level_scene = forest.get_node_or_null("Level")
	_check(hud != null and level_scene != null, "森林有关卡 + HUD")
	# 出战信息在角色头顶（信息牌），HUD 只留操作提示
	var plate := player.get_node_or_null("Nameplate")
	# 左下角那块"微精灵图标"：c263771 把它刷贴图的那句一起删了，只剩空框
	# 和经验环的暗色轨道，看起来像被什么盖住（用户 2026-12-05 报）。
	var hud_bl = forest.get_node_or_null("HUD")
	if hud_bl != null:
		var portrait = hud_bl.get("_portrait")
		_check(portrait != null and portrait.texture != null,
				"左下角微精灵头像有贴图（不是空框）")
		if portrait != null and portrait.texture != null:
			_check(portrait.texture.get_size().x >= 64.0,
					"头像贴图尺寸正常（%s）" % str(portrait.texture.get_size()))
	_check(plate != null, "玩家身上挂了 Nameplate（头顶信息牌）")
	if plate != null:
		var plate_labels: Array[Label3D] = []
		for c in plate.get_children():
			if c is Label3D:
				plate_labels.append(c as Label3D)
		_check(plate_labels.size() == 2, "信息牌是两行（实际 %d 行）" % plate_labels.size())
		if plate_labels.size() == 2:
			var active := Mage.active_mage()
			_check(active != null and plate_labels[0].text.contains(active.display_name)
					and plate_labels[0].text.contains("Lv."),
					"第一行是加护名 + 等级（实际「%s」）" % plate_labels[0].text)
			var spell_name := active.spell.display_name if active.spell != null else ""
			_check(plate_labels[1].text.contains(spell_name),
					"第二行有法术名（实际「%s」）" % plate_labels[1].text)
			_check(plate.global_position.y > 1.5, "信息牌在头顶（y=%.2f）" % plate.global_position.y)
			# 换加护时第一行要跟着变（信号接线）。set_loadout 会重置 acquired，
			# 测完切回 0，状态和这个套件开头一致。
			var before: String = plate_labels[0].text
			Mage.set_loadout(1)
			_check(plate_labels[0].text != before,
					"换加护后第一行跟着变（%s → %s）" % [before, plate_labels[0].text])
			Mage.set_loadout(0)
	if hud != null:
		_check(hud._status_line.text.contains("K 普攻"),
				"操作提示留在 HUD（实际「%s」）" % hud._status_line.text)
	if hud != null and level_scene != null:
		var bounds: Rect2 = level_scene.minimap_bounds()
		_check(bounds == level_scene.map.inside_bounds,
				"小地图矩形 = 异形区域的包围盒（实际 %s）" % str(bounds))
		_check(bounds.size.x > 220.0 and bounds.size.y > 120.0,
				"地图比旧版更大（%.0f×%.0f）" % [bounds.size.x, bounds.size.y])
		var vp := hud._minimap_cam.get_parent() as SubViewport
		_check(vp != null and not vp.transparent_bg, "小地图 SubViewport 不透明")
		# 四个角各站一次，看相机有没有被夹到地图外
		var half: float = hud._minimap_cam.size * 0.5
		var outside := 0
		var samples := [Vector3(-99, 0, -47), Vector3(99, 0, -47), Vector3(-99, 0, 47), Vector3(99, 0, 47)]
		for p in samples:
			player.global_position = p
			await get_tree().process_frame
			var c: Vector3 = hud._minimap_cam.global_position
			var left := c.x - half
			var right := c.x + half
			var top := c.z - half
			var bottom := c.z + half
			if left < bounds.position.x - 0.01 or right > bounds.end.x + 0.01 \
					or top < bounds.position.y - 0.01 or bottom > bounds.end.y + 0.01:
				outside += 1
		_check(outside == 0, "四个角上小地图相机都在地图里（出界 %d 次）" % outside)

	# 死亡流程复现：血量归零后应该暂停、弹出死亡面板，并且能解除暂停。
	GameState.health = 1.0
	GameState.damage_player(9999.0)
	await get_tree().process_frame
	print("DEATH paused=" + str(get_tree().paused) + " dead=" + str(GameState.dead))
	var death_screen = forest.get_node_or_null("DeathScreen")
	print("DEATH screen=" + str(death_screen != null) + " visible=" + str(death_screen._root.visible if death_screen != null else false))
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()

func _first_key(action: String) -> int:
	var events := InputMap.action_get_events(action)
	return int(events[0].physical_keycode) if not events.is_empty() else 0


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1


## 从生成的地图里找一格水（世界坐标）。找不到返回 null。
func _find_water(lvl) -> Variant:
	var gen := load("res://scripts/world/forest_map.gd")
	for cy in lvl.map.rows:
		for cx in lvl.map.cols:
			if lvl.map.cell_kind(cx, cy) == gen.Kind.WATER:
				return lvl.map.cell_center(cx, cy)
	return null
