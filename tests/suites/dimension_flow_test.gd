extends Node
## 测试：维度选择界面 + 分流（森林走选微精灵、其余直接进游戏）。
const MENU := "res://scenes/ui/dimension_menu.tscn"
const Shot := preload("res://tests/support/screenshot.gd")
## 机器人精英/BOSS 的原版帧表（与 monster_contract_test 一致，每套 40 帧）。
const ROBOT_ACTIONS := {"idle": 4, "move": 6, "attack": 6, "hurt": 2,
		"death": 6, "spawn": 4, "special_slam": 6, "special": 6}
var frames := 0
var _menu: Node
var _fails := 0

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	_menu = load(MENU).instantiate()
	get_tree().root.add_child(_menu)
	get_tree().current_scene = _menu

func _check(label: String, ok: bool) -> void:
	print("TEST %s  %s" % ["PASS" if ok else "FAIL", label])
	if not ok:
		_fails += 1


func _expect(ok: bool, label: String) -> void:
	_check(label, ok)

func _process(_d: float) -> void:
	frames += 1
	if frames == 20:
		Shot.shot(self, "user://test_dimension_menu.png")
		print("[截图] docs/dimension_menu.png")
	elif frames == 22:
		# 维度卡：两行字各自独立居中、都在卡里（2026-11-25 用户报“种族行偏左”）
		var cards := _find_buttons(_menu)
		var has_save := SaveSystem.has_save()
		_check("维度卡 %d 张（%s）" % [7 + (1 if has_save else 0), "含继续游戏" if has_save else "无存档"],
				cards.size() == 7 + (1 if has_save else 0))
		if not cards.is_empty():
			var card: Button = cards[0]
			var labels: Array = []
			for c in card.get_children():
				if c is Label:
					labels.append(c)
			_check("卡片里有名字 + 种族两个 Label（实际 %d）" % labels.size(), labels.size() == 2)
			if labels.size() == 2:
				for l in labels:
					var center_dx: float = absf((l.global_position.x + l.size.x * 0.5)
							- (card.global_position.x + card.size.x * 0.5))
					_check("「%s」水平居中（偏 %.2f px）" % [l.text, center_dx], center_dx <= 1.0)
					_check("「%s」在卡内" % l.text,
							l.global_position.y >= card.global_position.y
							and l.global_position.y + l.size.y <= card.global_position.y + card.size.y)
			var sb := card.get_theme_stylebox("normal") as StyleBoxTexture
			_check("卡片底用整块面板（不是 buttons/ 拟物图）",
					sb != null and sb.texture != null and sb.texture.resource_path.contains("panel_small"))
			var locked_temple := _find_dimension_card(_menu, "圣殿")
			_check("0 关通关时圣殿卡禁用并提示解锁条件",
					locked_temple != null and locked_temple.disabled
					and _has_label(locked_temple, ["通关任一维度后开放"]))
	elif frames == 25:
		_check("一共 7 个维度（实际 %d）" % Dimensions.ALL.size(),
				Dimensions.ALL.size() == 7)
		_check("地下城维度已删除", Dimensions.find("dungeon").is_empty())
		_check("天空维度已删除", Dimensions.find("sky").is_empty())
		_check("圣殿锁着，选不进去", Dimensions.select("temple").is_empty())
		_check("森林只需选一个初始微精灵", Dimensions.select("forest") and
				Dimensions.needs_hero_pick())
		_check("沙漠不用选角色", Dimensions.select("desert") and
				not Dimensions.needs_hero_pick())
		var d := Dimensions.to_dict()
		Dimensions.current_id = "forest"
		Dimensions.from_dict(d)
		_check("存档往返记住维度（%s）" % Dimensions.current_id,
				Dimensions.current_id == "desert")
		print("[分流] 沙漠 → 直接进游戏")
		var desert_card := _find_dimension_card(_menu, "沙漠")
		_check("沙漠卡可点", desert_card != null and not desert_card.disabled)
		if desert_card != null:
			desert_card.pressed.emit()
	elif frames == 38:
		_check("沙漠进的是沙漠关卡（现在=%s）" % get_tree().current_scene.name,
				get_tree().current_scene.name == "DesertLevel")
		_check("主角是骷髅人（实际 %s）" % str(Mage.primary.display_name),
				Mage.primary != null and Mage.primary.display_name == "骷髅人")
		var rig := get_tree().get_first_node_in_group("player").get_node("Rig")
		_check("角色分件换成了 skeleton（实际 %s）" % rig.actor_id(),
				rig.actor_id() == "skeleton")
		var props := get_tree().current_scene.get_node_or_null("Props")
		_check("边界撒了仙人掌（实际 %d 个）" % (props.get_child_count() if props else 0),
				props != null and props.get_child_count() == 34)
		_check("地面用沙漠专属地表贴图且 UV 居中",
				_ground_uses_terrain(get_tree().current_scene, "desert"))
		_check("骷髅人的专属数值挂上了（hero=%s）" % HeroStats.hero_id,
				HeroStats.active() and HeroStats.hero_id == "skeleton")
		_check("专属数值是骨密度/骨龄/重生", HeroStats.stats.size() == 3
				and HeroStats.stats.has("bone_density"))
		# 法师那三条（温度/湿度/精神）在维度主角身上要关掉，
		# 左下角那排表盘换成主角自己的
		_check("维度里关掉了法师的生存数值", not Survival.active)
		var hud := get_tree().current_scene.get_node_or_null("HUD")
		_check("左下角换成主角的三条（法师那三条藏起来）",
				hud._hero_gauges.size() == 3 and hud._hero_gauges[0].visible
				and not hud._survival_gauges[0].visible)
		# 审查 S5：CLEARED 存档读回后必须把圣殿门补回来，否则是空场软锁
		var lvl: Node = get_tree().current_scene.get_node_or_null("Level")
		if lvl != null and lvl.has_method("from_dict"):
			lvl.from_dict({"phase": 2, "time_left": 0.0, "difficulty": 1.0})
			_check("CLEARED 存档读回后补刷了圣殿门",
					get_tree().current_scene.find_child("TempleGate", true, false) != null)
		Shot.shot(self, "user://test_dim_desert.png")
		print("[截图] user://_dim_desert.png")
	elif frames == 44:
		get_tree().change_scene_to_file(MENU)
	elif frames == 50:
		_menu = get_tree().current_scene
		print("[分流] 森林 → 选人界面")
		var forest_card := _find_dimension_card(_menu, "森林")
		_check("森林卡可点", forest_card != null and not forest_card.disabled)
		if forest_card != null:
			forest_card.pressed.emit()
	elif frames == 62:
		_check("森林确实走到选人界面（现在=%s）" % get_tree().current_scene.name,
				get_tree().current_scene.name == "MainMenu")
		set_process(false)
		_run_temple_panel_flow()


## 圣殿选择面板的真实界面流程：
## 通关解锁 → 首次点击只弹面板（1 关也弹）→ 取消不改维度/存档 → 未通关按钮不生效 →
## 选定才进圣殿并初始化主角/操作/来源 → 六维全显示且不越界 → 多选不同主角 / 森林 Sylwen 的 J/K。
func _run_temple_panel_flow() -> void:
	SaveSystem.delete_save()
	TempleProgress.reset()
	GameState.reset_all()
	Dimensions.current_id = "forest"
	SaveSystem.save_game()
	TempleProgress.mark_cleared("desert")
	get_tree().change_scene_to_file(MENU)
	await _wait(0.15)
	await get_tree().process_frame
	_menu = get_tree().current_scene
	var temple_card := _find_dimension_card(_menu, "圣殿")
	_check("维度界面里找得到圣殿卡", temple_card != null)
	_check("通关 1 个维度后圣殿卡可点（disabled=%s）" % (str(temple_card.disabled) if temple_card != null else "无"),
			temple_card != null and not temple_card.disabled)
	_check("通关后 Dimensions.select(\"temple\") 选得进去", not Dimensions.select("temple").is_empty())
	Dimensions.current_id = "forest"
	var save_before := FileAccess.get_file_as_string(SaveSystem.save_path())
	# 连点两次圣殿卡：只弹一个面板，不改当前维度 / 存档
	temple_card.pressed.emit()
	temple_card.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var panel := _temple_panel(_menu)
	_check("点击圣殿卡先弹出选择面板（而非直接切场景）",
			panel != null and panel.is_visible_in_tree() and get_tree().current_scene == _menu)
	_check("连点圣殿卡只生成一个面板（实际 %d）" % _temple_panel_count(_menu),
			_temple_panel_count(_menu) == 1)
	_check("弹面板不切维度（当前 %s）" % Dimensions.current_id,
			Dimensions.current_id == "forest")
	_check("弹面板不改存档", SaveSystem.has_save()
			and FileAccess.get_file_as_string(SaveSystem.save_path()) == save_before)
	if panel != null:
		var heroes := _temple_hero_buttons(panel)
		_check("只通关 1 关也只列 1 个已通关主角（实际 %d）" % heroes.size(),
				heroes.size() == 1 and _menu.find_child("TempleHero_desert", true, false) != null
				and _menu.find_child("TempleHero_forest", true, false) == null)
		_check("面板写清维度进度与当前伤害加成",
				_has_label(panel, ["维度进度", "1 / 6", "+22%"]))
		_check("主角卡片展示维度 / 主角",
				_has_label(panel, ["沙漠", "骷髅人"]))
		_check("主角卡片展示进度 / 通关伤害加成 / 维度能力",
				_has_label(panel, ["进度：已通关", "+10%"])
				and _has_label(panel, ["沙骨护甲", "伤害 +12%"]))
	# 取消：面板关闭，不切场景、不改维度/存档
	var back := _menu.find_child("TempleBack", true, false) as Button
	_check("面板有返回取消按钮", back != null)
	if back != null:
		back.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("返回取消关闭面板", _temple_panel(_menu) == null)
	_check("返回取消不影响当前维度（%s）" % Dimensions.current_id,
			Dimensions.current_id == "forest" and get_tree().current_scene == _menu)
	_check("返回取消不影响存档", SaveSystem.has_save()
			and FileAccess.get_file_as_string(SaveSystem.save_path()) == save_before)
	# 未通关维度的按钮即使被触发也不切场景
	temple_card.pressed.emit()
	await get_tree().process_frame
	panel = _temple_panel(_menu)
	var saved_progress := TempleProgress.to_dict()
	TempleProgress.reset()
	var stale_card := _menu.find_child("TempleHero_desert", true, false) as Button
	_check("面板里能找到已通关主角按钮", stale_card != null)
	if stale_card != null:
		stale_card.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("未通关后点旧按钮不会切场景或选进圣殿",
			get_tree().current_scene == _menu and Dimensions.current_id == "forest")
	TempleProgress.from_dict(saved_progress)
	var back2 := _menu.find_child("TempleBack", true, false) as Button
	if back2 != null:
		back2.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("越权尝试后仍可取消关闭面板", _temple_panel(_menu) == null)
	# 选定沙漠 → 连点两次只切一次，初始化骷髅人 / 操作 / 来源
	temple_card.pressed.emit()
	await get_tree().process_frame
	var desert_hero := _menu.find_child("TempleHero_desert", true, false) as Button
	_check("面板提供已通关的沙漠主角按钮", desert_hero != null)
	if desert_hero != null:
		desert_hero.pressed.emit()
		desert_hero.pressed.emit()
	await _wait(0.5)
	await get_tree().process_frame
	var cs: Node = get_tree().current_scene
	var path: String = str(cs.scene_file_path) if cs != null else ""
	_check("维度界面选定后进入 temple.tscn（当前 %s）" % path, path.ends_with("temple.tscn"))
	_check("单关通关选沙漠：骷髅人 + 来源 desert（%s / %s）"
			% [HeroStats.hero_id, TempleProgress.source_dimension],
			HeroStats.hero_id == "skeleton" and Mage.primary != null
			and Mage.primary.rig_sprite == "skeleton"
			and TempleProgress.source_dimension == "desert" and TempleProgress.in_temple)
	_check("选定进圣殿时清掉单局存档且已选中 temple",
			not SaveSystem.has_save() and Dimensions.current_id == "temple")
	_check("骷髅人圣殿操作提示为 K 骨刀 / J 骨刺",
			_has_visible_label(cs.get_node_or_null("HUD"), ["K 骨刀", "J 骨刺"]))
	_check("沙漠通关 + 1 维通关：圣殿内主角伤害 +22%%（×%.2f）"
			% PlayerEffects.damage_scale(),
			is_equal_approx(PlayerEffects.damage_scale(), 1.22))

	# 回到维度界面（离开圣殿后加成复位）；六维全通验证完整显示与多选
	get_tree().change_scene_to_file(MENU)
	await _wait(0.15)
	await get_tree().process_frame
	_check("离开圣殿后伤害加成失效（×%.2f）" % PlayerEffects.damage_scale(),
			not TempleProgress.in_temple and is_equal_approx(PlayerEffects.damage_scale(), 1.0))
	_menu = get_tree().current_scene
	TempleProgress.reset()
	for id in TempleProgress.TEMPLE_IDS:
		TempleProgress.mark_cleared(id)
	Dimensions.current_id = "forest"
	SaveSystem.save_game()
	var save_all := FileAccess.get_file_as_string(SaveSystem.save_path())
	temple_card = _find_dimension_card(_menu, "圣殿")
	if temple_card != null:
		temple_card.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	panel = _temple_panel(_menu)
	_check("六维全通时点击圣殿仍先弹面板", panel != null and panel.is_visible_in_tree())
	if panel != null:
		var heroes6 := _temple_hero_buttons(panel)
		_check("六位已通关主角全部列出（实际 %d）" % heroes6.size(), heroes6.size() == 6)
		var viewport := get_viewport().get_visible_rect()
		var all_inside := true
		var no_overlap := true
		var labels_ok := true
		var expect_names := {
			"forest": ["森林", "Sylwen"],
			"desert": ["沙漠", "骷髅人"],
			"ocean": ["海洋", "鲨鱼娘"],
			"swamp": ["污地", "泥人"],
			"volcano": ["火山", "火焰人"],
			"glacier": ["冰川", "冰人"],
		}
		for i in heroes6.size():
			var b: Button = heroes6[i]
			if not b.is_visible_in_tree() or not viewport.encloses(b.get_global_rect()):
				all_inside = false
			var id := str(b.name).trim_prefix("TempleHero_")
			for needle in expect_names.get(id, []):
				if not _has_label(b, [needle]):
					labels_ok = false
			if not _has_label(b, ["进度：已通关", "+10%"]):
				labels_ok = false
			for j in range(i + 1, heroes6.size()):
				if b.get_global_rect().intersects((heroes6[j] as Button).get_global_rect()):
					no_overlap = false
			for lab in b.find_children("*", "Label", true, false):
				var lr := (lab as Label).get_global_rect()
				if not b.get_global_rect().encloses(lr):
					labels_ok = false
		_check("六张主角卡都在可视区域内（视口 %s）" % str(viewport.size), all_inside)
		_check("六张主角卡互不重叠", no_overlap)
		_check("六位主角卡都写清维度/主角/进度/伤害加成且文字不越界", labels_ok)
		_check("面板总进度与总伤害加成正确（6 / 6 · +87%）",
				_has_label(panel, ["6 / 6", "+87%"]))
		_check("面板里没有圣殿/未通关维度卡",
				_menu.find_child("TempleHero_temple", true, false) == null
				and _temple_hero_buttons(panel).size() == 6)
	var back_all := _menu.find_child("TempleBack", true, false) as Button
	if back_all != null:
		back_all.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("六维面板取消后不改维度/存档",
			_temple_panel(_menu) == null and Dimensions.current_id == "forest"
			and FileAccess.get_file_as_string(SaveSystem.save_path()) == save_all)

	# 多选①：六维全通时选海洋 → 鲨鱼娘 + 手动潮涌弹 + 来源 ocean
	temple_card = _find_dimension_card(_menu, "圣殿")
	if temple_card != null:
		temple_card.pressed.emit()
	await get_tree().process_frame
	var ocean_hero := _menu.find_child("TempleHero_ocean", true, false) as Button
	_check("六维面板可选海洋主角", ocean_hero != null)
	if ocean_hero != null:
		ocean_hero.pressed.emit()
	await _wait(0.5)
	await get_tree().process_frame
	cs = get_tree().current_scene
	path = str(cs.scene_file_path) if cs != null else ""
	_check("多选海洋进入圣殿（当前 %s）" % path, path.ends_with("temple.tscn"))
	_check("多选海洋初始化鲨鱼娘 / 来源 ocean / 手动操作",
			HeroStats.hero_id == "shark" and Mage.primary != null
			and Mage.primary.rig_sprite == "shark"
			and TempleProgress.source_dimension == "ocean"
			and not Survival.active
			and _has_visible_label(cs.get_node_or_null("HUD"), ["J", "潮涌弹", "手动"]))
	_check("六维全通圣殿内总伤害加成 +87%%（×%.2f）" % PlayerEffects.damage_scale(),
			is_equal_approx(PlayerEffects.damage_scale(), 1.87))

	# 多选②：回维度界面再选森林 → Sylwen 直接进圣殿（不走森林关卡/选人），J/K 都有效
	get_tree().change_scene_to_file(MENU)
	await _wait(0.15)
	await get_tree().process_frame
	_menu = get_tree().current_scene
	temple_card = _find_dimension_card(_menu, "圣殿")
	if temple_card != null:
		temple_card.pressed.emit()
	await get_tree().process_frame
	var forest_hero := _menu.find_child("TempleHero_forest", true, false) as Button
	_check("六维面板可选森林 Sylwen", forest_hero != null)
	if forest_hero != null:
		forest_hero.pressed.emit()
	await _wait(0.5)
	await get_tree().process_frame
	cs = get_tree().current_scene
	path = str(cs.scene_file_path) if cs != null else ""
	_check("多选森林直接进圣殿而不是森林关卡（当前 %s）" % path,
			path.ends_with("temple.tscn") and not path.contains("forest_level")
			and cs.name != "MainMenu")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var rig := player.get_node_or_null("Rig") if player != null else null
	_check("森林来源在圣殿是 Sylwen + 初始微精灵 + 森林操作（hero=%s / rig=%s）"
			% [HeroStats.hero_id, str(rig.actor_id()) if rig != null else "无"],
			HeroStats.hero_id == "" and Mage.primary != null and Mage.primary_index >= 0
			and rig != null and rig.actor_id() == "sylwen_player"
			and TempleProgress.source_dimension == "forest" and TempleProgress.in_temple
			and Survival.active)
	var fhud := cs.get_node_or_null("HUD")
	_check("森林 Sylwen 圣殿 HUD 显示 K 普攻 / J 元素",
			_has_visible_label(fhud, ["K 普攻", "J 元素"]))
	var boss := get_tree().get_first_node_in_group("boss") as Node3D
	if boss != null:
		boss.set_physics_process(false)
	var caster := player.get_node_or_null("SpellCaster") if player != null else null
	var proj := get_tree().get_first_node_in_group("projectile_container")
	if caster != null and proj != null:
		var basic0 := int(caster.get("basic_casts"))
		var count0 := proj.get_child_count()
		Input.action_press("scroll_cast")
		await get_tree().process_frame
		await get_tree().process_frame
		Input.action_release("scroll_cast")
		await get_tree().physics_frame
		_check("森林 Sylwen 在圣殿 K 普攻有效（%d → %d，弹体 %d → %d）"
				% [basic0, int(caster.get("basic_casts")), count0, proj.get_child_count()],
				int(caster.get("basic_casts")) > basic0 and proj.get_child_count() > count0)
		await _wait(0.12)
		var elem0 := int(caster.get("elemental_casts"))
		var count1 := proj.get_child_count()
		Input.action_press("elemental_attack")
		await get_tree().process_frame
		await get_tree().process_frame
		Input.action_release("elemental_attack")
		await get_tree().physics_frame
		_check("森林 Sylwen 在圣殿 J 元素攻击有效（%d → %d，弹体 %d → %d）"
				% [elem0, int(caster.get("elemental_casts")), count1, proj.get_child_count()],
				int(caster.get("elemental_casts")) > elem0 and proj.get_child_count() > count1)
	_check("森林 Sylwen 六维全通时圣殿伤害加成 +87%%（×%.2f）"
			% PlayerEffects.damage_scale(),
			is_equal_approx(PlayerEffects.damage_scale(), 1.87))
	await _run_temp_flow()


func _run_temp_flow() -> void:
	SaveSystem.delete_save()
	for id in ["swamp", "volcano", "glacier"]:
		await _test_temp_level(id)
	SaveSystem.delete_save()
	TempleProgress.reset()
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()


## 污地 / 火山 / 冰川的临时版真实关卡流程：
## 主题+主角保留 / 能移动 / 按住 J 连发并松开停火 / 120 秒 30·60·90 三只机器人精英 /
## 倒计时后 BOSS、击败才开门 / 通关记录 / 存读档恢复阶段。
func _test_temp_level(id: String) -> void:
	var spec := Dimensions.find(id)
	var sprite := Dimensions.hero_sprite(id)
	Dimensions.select(id)
	_expect(Dimensions.level_scene().ends_with("dimension_level.tscn"),
			"%s 仍回通用维度关卡（路由兼容）" % id)
	var ctx := await _open_dimension(id)
	var root: Node = ctx["root"]
	var lvl: Node = ctx["level"]
	var player := get_tree().get_first_node_in_group("player") as Node3D
	_expect(player != null and Mage.primary != null and Mage.primary.rig_sprite == sprite
			and HeroStats.hero_id == sprite,
			"%s 主角 = %s（%s）" % [id, str(spec.get("hero", "?")), sprite])
	_expect(not Survival.active, "%s 不启用森林三条生存数值" % id)
	if id == "swamp":
		_expect(HeroStats.active() and HeroStats.stats.size() == 3,
				"污地保留泥人专属数值（泥量 / 湿度 / 养分）")
	_expect(is_equal_approx(float(lvl.survive_time), 120.0)
			and is_equal_approx(float(lvl.elite_base_scale), 0.65)
			and int(lvl.elite_count) == 3
			and is_equal_approx(float(lvl.boss_power_scale), 0.6)
			and lvl.phase == 0,
			"%s 临时版配置：2 分钟 / 3 只精英（0.65 起）/ BOSS ×0.6" % id)
	var props := root.get_node_or_null("Props")
	_expect(_ground_uses_terrain(root, id)
			and props != null and props.get_child_count() > 0,
			"%s 使用专属地表贴图且 UV 居中 + 边界摆件 %d 个"
			% [id, props.get_child_count() if props != null else 0])
	var hud := root.get_node_or_null("HUD")
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(_has_visible_label(hud, [str(spec.get("name", "")), "存活"]),
			"%s HUD 顶部横幅显示维度 + 存活" % id)
	_expect(_has_visible_label(hud, ["J", "手动"]),
			"%s HUD 状态行提示 J 手动攻击" % id)

	# 元素核查：三位主角的元素对四种机器人精英 + BOSS 至少 50% 伤害（无免疫）
	var spell_element := int(Dimensions.hero_mage(id).spell.element)
	var min_eff := 2.0
	for enemy_path in ["res://scenes/enemies/robot_shield.tscn",
			"res://scenes/enemies/robot_cannon.tscn",
			"res://scenes/enemies/robot_blade.tscn",
			"res://scenes/enemies/robot_bomb.tscn",
			"res://scenes/enemies/boss_robot.tscn"]:
		var enemy: Node3D = (load(enemy_path) as PackedScene).instantiate() as Node3D
		min_eff = minf(min_eff, Elements.effectiveness(spell_element, int(enemy.get("element"))))
		enemy.free()
	_expect(min_eff >= 0.5 - 0.001,
			"%s 对机器人精英 / BOSS 至少 50%% 伤害（最低 ×%.2f）" % [id, min_eff])

	# ── 真实按键移动 ──
	player.global_position = Vector3.ZERO
	(player as CharacterBody3D).velocity = Vector3.ZERO
	await get_tree().physics_frame
	var pos0 := player.global_position
	Input.action_press("move_right")
	for i in 4:
		await get_tree().physics_frame
	Input.action_release("move_right")
	_expect(player.global_position.distance_to(pos0) > 0.05,
			"%s 真实输入能移动（%.2f 米）" % [id, player.global_position.distance_to(pos0)])
	player.global_position = Vector3.ZERO
	(player as CharacterBody3D).velocity = Vector3.ZERO

	# ── 手动攻击：不按不出手，按住 J 连发，松开停火 ──
	for e in lvl.enemies.get_children():
		e.queue_free()
	await get_tree().process_frame
	var target := _spawn_target(root, player.global_position + Vector3(3.5, 0.0, 0.0))
	var caster: Node = player.get_node("SpellCaster")
	var casts0 := int(caster.get("elemental_casts"))
	var target_hp0 := float(target.health)
	await get_tree().create_timer(0.6).timeout
	_expect(int(caster.get("elemental_casts")) == casts0
			and is_equal_approx(float(target.health), target_hp0),
			"%s 不按 J 不会自动攻击" % id)
	Input.action_press("elemental_attack")
	await get_tree().create_timer(1.8).timeout
	var held_casts := int(caster.get("elemental_casts"))
	Input.action_release("elemental_attack")
	await get_tree().process_frame
	var stopped_casts := int(caster.get("elemental_casts"))
	_expect(held_casts >= casts0 + 2,
			"%s 按住 J 按冷却连发（%d → %d）" % [id, casts0, held_casts])
	_expect(target_hp0 - float(target.health) > 0.0,
			"%s 手动攻击有有效输出（%.1f）" % [id, target_hp0 - float(target.health)])
	await get_tree().create_timer(1.2).timeout
	_expect(int(caster.get("elemental_casts")) == stopped_casts,
			"%s 松开 J 后停火（仍 %d 次）" % [id, stopped_casts])
	_expect(GameState.health >= GameState.max_health - 0.01,
			"%s 手动攻击不自伤（血 %.1f）" % [id, GameState.health])
	if id != "swamp":
		_expect(is_equal_approx(Survival.get_stat(Survival.TEMPERATURE).value, 50.0)
				and is_equal_approx(Survival.get_stat(Survival.HUMIDITY).value, 50.0),
				"%s 法术不推动森林数值（温度/湿度仍 50）" % id)
	target.queue_free()
	await get_tree().process_frame

	# ── 真实关卡 _process：扣除开局已用时间后可控推进 30/60/90/120 秒 ──
	_advance_level_to(lvl, 29.5)
	_expect(_robot_elites(lvl).is_empty() and lvl.current_elite() == null,
			"%s 30 秒前没有精英" % id)
	_advance_level_to(lvl, 30.5)
	var robots := _robot_elites(lvl)
	_expect(robots.size() == 1 and str(robots[0].get("monster_id")) == "robot_shield"
			and lvl.current_elite() == robots[0]
			and _variant_frames_ok(robots[0], id, "robot_shield", 112),
			"%s 30 秒后出第一只精英（盾卫）" % id)
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(_has_visible_label(hud, ["精英"]), "%s HUD 显示精英横幅" % id)

	_advance_level_to(lvl, 45.0)
	var survive_save: Dictionary = lvl.to_dict()
	_advance_level_to(lvl, 59.5)
	_expect(_robot_elites(lvl).size() == 1, "%s 60 秒前仍只有 1 只精英" % id)
	_advance_level_to(lvl, 60.5)
	robots = _robot_elites(lvl)
	_expect(robots.size() == 2 and str(robots[1].get("monster_id")) == "robot_cannon"
			and _variant_frames_ok(robots[1], id, "robot_cannon", 112),
			"%s 60 秒后出第二只精英（重炮）" % id)
	_advance_level_to(lvl, 89.5)
	_expect(_robot_elites(lvl).size() == 2, "%s 90 秒前仍只有 2 只精英" % id)
	_advance_level_to(lvl, 90.5)
	robots = _robot_elites(lvl)
	_expect(robots.size() == 3
			and str(robots[0].get("monster_id")) == "robot_shield"
			and str(robots[1].get("monster_id")) == "robot_cannon"
			and str(robots[2].get("monster_id")) == "robot_blade"
			and _elites_variant_ok(robots, id),
			"%s 90 秒后出第三只精英（割裂），顺序盾卫→重炮→割裂" % id)
	var scales_ok := true
	for i in robots.size():
		if not is_equal_approx(float(robots[i].get("power_scale")), 0.65 + 0.10 * i):
			scales_ok = false
	_expect(scales_ok, "%s 精英强度 0.65 / 0.75 / 0.85" % id)
	_advance_level_to(lvl, 119.5)
	_expect(lvl.phase == 0 and lvl.current_boss() == null
			and _robot_elites(lvl).size() == 3
			and _elites_variant_ok(robots, id),
			"%s 120 秒前仍是存活阶段、不再多刷精英" % id)

	# ── SURVIVE 阶段公开 to_dict / from_dict 还原 ──
	for e in lvl.enemies.get_children():
		e.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	lvl.from_dict(survive_save)
	var restored: Dictionary = lvl.to_dict()
	_expect(lvl.phase == 0
			and is_equal_approx(float(restored.get("time_left", -1.0)), float(survive_save.get("time_left", -2.0)))
			and int(restored.get("elite_index", -1)) == int(survive_save.get("elite_index", -2))
			and is_equal_approx(float(restored.get("elite_timer", -1.0)), float(survive_save.get("elite_timer", -2.0))),
			"%s SURVIVE 存读档还原倒计时与精英进度" % id)
	_advance_level_to(lvl, 60.5)
	robots = _robot_elites(lvl)
	_expect(robots.size() == 1 and str(robots[0].get("monster_id")) == "robot_cannon"
			and lvl.current_elite() == robots[0]
			and _variant_frames_ok(robots[0], id, "robot_cannon", 112),
			"%s 读档后按原节奏在 60 秒补出重炮" % id)
	_advance_level_to(lvl, float(lvl.survive_time) + 0.1)
	await get_tree().process_frame
	var boss := lvl.current_boss() as Node3D
	_expect(lvl.phase == 1 and boss != null and str(boss.get("monster_id")) == "boss_robot"
			and _variant_frames_ok(boss, id, "boss_robot", 144),
			"%s 120 秒到点进入 BOSS 阶段（铁骸巨像）" % id)
	_expect(boss != null
			and is_equal_approx(float(boss.get("max_health")), 540.0)
			and is_equal_approx(float(boss.get("power_scale")), 0.6)
			and is_equal_approx(float(boss.get("contact_damage")), 9.0)
			and is_equal_approx(float(boss.get("slam_damage")), 13.8)
			and is_equal_approx(float(boss.get("charge_damage")), 15.0)
			and is_equal_approx(float(boss.get("barrage_damage")), 4.8),
			"%s BOSS 按 ×0.6 缩放（540 血 / 重踏 13.8 / 冲撞 15）" % id)
	_expect(lvl.current_elite() == null and lvl.get_node_or_null("TempleGate") == null
			and not TempleProgress.is_cleared(id),
			"%s 击败 BOSS 前不开门、不记通关" % id)
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(_has_visible_label(hud, ["BOSS", "铁骸巨像"]),
			"%s HUD 显示 BOSS 横幅" % id)

	# 真实手动攻击能打掉 BOSS 血（火/冰打火属性机器人不吃免疫）
	if boss != null:
		boss.set_physics_process(false)
		boss.global_position = player.global_position + Vector3(3.5, 0.0, 0.0)
		var boss_hp0 := float(boss.health)
		await get_tree().create_timer(1.0).timeout
		Input.action_press("elemental_attack")
		for i in 4:
			await get_tree().process_frame
		Input.action_release("elemental_attack")
		await get_tree().create_timer(0.4).timeout
		var boss_dealt := boss_hp0 - float(boss.health)
		var boss_hit_ok := boss_dealt > 0.0
		if id != "swamp":
			boss_hit_ok = boss_dealt >= float(Dimensions.hero_mage(id).spell.damage) - 0.01
		_expect(boss_hit_ok,
				"%s 手动攻击能打掉 BOSS 血（%.1f%s）"
				% [id, boss_dealt, "" if id == "swamp" else "，至少原元素弹伤害"])

	# ── BOSS 阶段真实存档 → 读档恢复阶段与血量 ──
	if boss != null:
		boss.set("health", 300.0)
		SaveSystem.save_game()
		await _close_level(ctx)
		ctx = await _open_dimension(id, false)
		root = ctx["root"]
		lvl = ctx["level"]
		hud = root.get_node_or_null("HUD")
		var loaded := SaveSystem.load_game()
		var boss2 := lvl.current_boss() as Node3D
		_expect(loaded and lvl.phase == 1 and boss2 != null
				and is_equal_approx(float(boss2.health), 300.0)
				and _variant_frames_ok(boss2, id, "boss_robot", 144),
				"%s 读档恢复 BOSS 阶段与血量（%.0f）" % [id, float(boss2.health) if boss2 != null else 0.0])
		_expect(Dimensions.current_id == id and HeroStats.hero_id == sprite,
				"%s 读档保留维度与主角（%s / %s）" % [id, Dimensions.current_id, HeroStats.hero_id])
		if boss2 != null:
			boss2.set_physics_process(false)
			boss2.call("take_damage", 99999.0, Vector3.ZERO, 0.0)
		await get_tree().process_frame
		await get_tree().process_frame

	# ── 击败 BOSS：清空 + 通关记录 + 对应圣殿门 ──
	_expect(lvl.phase == 2 and TempleProgress.is_cleared(id) and lvl.current_boss() == null,
			"%s 击败 BOSS 后清空并记录通关" % id)
	var gate := lvl.get_node_or_null("TempleGate")
	_expect(gate != null and bool(gate.get("unlocked"))
			and str(gate.get("source_dimension")) == id,
			"%s 清空后出现对应圣殿门（来源 %s）" % [id, str(gate.get("source_dimension")) if gate != null else "无"])
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(hud != null and _has_visible_label(hud, [str(spec.get("name", "")), "清空"]),
			"%s HUD 显示清空" % id)

	# ── CLEARED 阶段真实存档 → 读档恢复清空与圣殿门 ──
	SaveSystem.save_game()
	await _close_level(ctx)
	ctx = await _open_dimension(id, false)
	root = ctx["root"]
	lvl = ctx["level"]
	var loaded2 := SaveSystem.load_game()
	var gate2 := lvl.get_node_or_null("TempleGate")
	_expect(loaded2 and lvl.phase == 2 and gate2 != null
			and str(gate2.get("source_dimension")) == id and TempleProgress.is_cleared(id),
			"%s 读档恢复清空阶段、通关记录与圣殿门" % id)
	if gate2 != null:
		gate2.call("interact")
		await get_tree().process_frame
		var box := get_tree().get_first_node_in_group("dialogue_box")
		var buttons := _visible_buttons(box)
		_expect(buttons.size() == 2, "%s 圣殿门弹出两个可见选项" % id)
		if buttons.size() >= 2:
			buttons[1].pressed.emit()
			await get_tree().create_timer(1.6).timeout
	await _close_level(ctx)
	SaveSystem.delete_save()
	TempleProgress.reset()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _temple_panel(menu: Node) -> Control:
	if menu == null:
		return null
	return menu.find_child("TemplePanel", true, false) as Control


func _temple_panel_count(menu: Node) -> int:
	if menu == null:
		return 0
	var n := 0
	for c in menu.find_children("TemplePanel", "Control", true, false):
		if not c.is_queued_for_deletion():
			n += 1
	return n


func _temple_hero_buttons(panel: Node) -> Array:
	var out: Array = []
	if panel == null:
		return out
	for b in panel.find_children("*", "Button", true, false):
		if str(b.name).begins_with("TempleHero_") and (b as Button).is_visible_in_tree():
			out.append(b)
	return out


func _has_label(node: Node, needles: Array) -> bool:
	if node == null:
		return false
	for c in node.find_children("*", "Label", true, false):
		var l := c as Label
		if l == null or not l.is_visible_in_tree():
			continue
		var ok := true
		for needle in needles:
			if not l.text.contains(str(needle)):
				ok = false
				break
		if ok:
			return true
	return false


func _find_dimension_card(menu: Node, title: String) -> Button:
	if menu == null:
		return null
	for b in _find_buttons(menu):
		var button := b as Button
		for ch in button.get_children():
			if ch is Label and (ch as Label).text == title:
				return button
	return null


func _open_dimension(id: String, reset_progress: bool = true) -> Dictionary:
	var old := get_tree().current_scene
	if old != null and is_instance_valid(old) and old != get_tree().root:
		old.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	Dimensions.select(id)
	Mage.set_hero(Dimensions.hero_mage(id))
	HeroStats.setup(Dimensions.hero_sprite(id))
	GameState.reset_all()
	if reset_progress:
		TempleProgress.reset()
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	var root: Node = load(Dimensions.level_scene()).instantiate()
	holder.add_child(root)
	await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout
	var lvl: Node = root.get_node("Level")
	lvl.set_process(false)
	return {"holder": holder, "root": root, "level": lvl}


func _close_level(ctx: Dictionary) -> void:
	var holder: Variant = ctx.get("holder")
	if is_instance_valid(holder):
		(holder as Node).queue_free()
		ctx["holder"] = null
	await get_tree().process_frame
	await get_tree().process_frame


func _advance_level_to(lvl: Node, elapsed_target: float) -> void:
	var elapsed := float(lvl.survive_time) - float(lvl.time_left)
	var delta := elapsed_target - elapsed
	if delta > 0.0:
		lvl._process(delta)


func _robot_elites(lvl: Node) -> Array:
	var out: Array = []
	for e in lvl.enemies.get_children():
		var id := str(e.get("monster_id")) if e != null else ""
		if id in ["robot_shield", "robot_cannon", "robot_blade", "robot_bomb"]:
			out.append(e)
	return out


## 通过实际 Sprite.sprite_frames 验证机器人变体：绑定目录、原版尺寸、8 个动作共 40 帧。
func _variant_frames_ok(node: Node, dimension: String, monster_id: String, frame_size: int) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	if str(node.get("sprite_variant")) != dimension:
		return false
	var sprite := node.get_node_or_null("Sprite") as AnimatedSprite3D
	if sprite == null or sprite.sprite_frames == null:
		return false
	var frames := sprite.sprite_frames
	var dir := "res://assets/sprites/monsters/%s/%s" % [monster_id, dimension]
	for action in ROBOT_ACTIONS:
		var count := int(ROBOT_ACTIONS[action])
		if not frames.has_animation(action) or frames.get_frame_count(action) != count:
			return false
		for i in range(count):
			var tex := frames.get_frame_texture(action, i)
			if tex == null or tex.get_size() != Vector2(frame_size, frame_size):
				return false
			if tex.resource_path != "%s/%s_%02d.png" % [dir, action, i]:
				return false
	return true


func _elites_variant_ok(robots: Array, dimension: String) -> bool:
	if robots.size() < 3:
		return false
	var expected := [["robot_shield", 112], ["robot_cannon", 112], ["robot_blade", 112]]
	for i in expected.size():
		var monster_id := str(expected[i][0])
		if str(robots[i].get("monster_id")) != monster_id:
			return false
		if not _variant_frames_ok(robots[i], dimension, monster_id, int(expected[i][1])):
			return false
	return true


func _visible_buttons(node: Node) -> Array:
	var out: Array = []
	if node == null:
		return out
	for c in node.find_children("*", "Button", true, false):
		var b := c as Button
		if b != null and b.is_visible_in_tree():
			out.append(b)
	return out


func _has_visible_label(node: Node, needles: Array) -> bool:
	if node == null:
		return false
	for c in node.find_children("*", "Label", true, false):
		var label := c as Label
		if label == null or not label.is_visible_in_tree():
			continue
		var ok := true
		for n in needles:
			if not label.text.contains(str(n)):
				ok = false
				break
		if ok:
			return true
	return false


func _spawn_target(root: Node, pos: Vector3) -> Node3D:
	var target := load("res://scenes/enemies/beast.tscn").instantiate() as Node3D
	root.add_child(target)
	target.global_position = pos
	target.set_physics_process(false)
	target.set("max_health", 1000.0)
	target.set("health", 1000.0)
	target.set("contact_damage", 0.0)
	target.set("move_speed", 0.0)
	return target


## 地面用的是不是该维度专属的整张地表贴图，且 UV 居中铺在 150m 地面上。
func _ground_uses_terrain(scene: Node, id: String) -> bool:
	if scene == null:
		return false
	var mesh := scene.get_node_or_null("Ground/Mesh") as MeshInstance3D
	if mesh == null:
		return false
	var mat := mesh.material_override as StandardMaterial3D
	if mat == null or mat.albedo_texture == null:
		return false
	return mat.albedo_texture.resource_path == "res://assets/sprites/terrain/%s.png" % id \
			and mat.uv1_scale.is_equal_approx(Vector3(1.125, 1.125, 1.0)) \
			and mat.uv1_offset.is_equal_approx(Vector3(-0.0625, -0.0625, 0.0)) \
			and not mat.texture_repeat \
			and mat.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST \
			and mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED


## 把界面里的按钮按树序收出来（维度卡就是 GridContainer 里的 Button）。
func _find_buttons(n: Node, out: Array = []) -> Array:
	for c in n.get_children():
		if c is Button:
			out.append(c)
		_find_buttons(c, out)
	return out
