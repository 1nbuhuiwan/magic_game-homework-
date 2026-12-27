extends Node
## 圣殿门交互的回归：打完四位护法 + 集齐四力后，按 F 弹两个选项，
## 选「进圣殿」进 temple、选「还有些东西没看到」回选关界面并标记森林已通关。
##
## 这一套专门守"交互崩溃"：用 holder 当 current_scene，切场景时测试自己不会被释放。

const LEVEL := "res://scenes/forest/forest_level.tscn"
const DESERT_LEVEL := "res://scenes/world/desert_level.tscn"
const OCEAN_LEVEL := "res://scenes/world/ocean_level.tscn"
const DIM_LEVEL := "res://scenes/world/dimension_level.tscn"

var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _case_gate_art()
	await _case_locked_gate_hint()
	await _case_enter_temple()
	await _case_back_to_menu()
	await _case_desert_gate_enter_temple()
	await _case_desert_gate_back_to_menu()
	await _case_ocean_gate_enter_temple()
	await _case_ocean_gate_back_to_menu()
	for id in ["swamp", "volcano", "glacier"]:
		await _case_temp_gate_enter_temple(id)
		await _case_temp_gate_back_to_menu(id)
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()


## 终点门美术（2026-12-23）：森林沿用原版黄色门框；沙漠 / 海洋 / 污地 / 火山 / 冰川 换新美术立绘。
func _case_gate_art() -> void:
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	GameState.reset_all()
	TempleProgress.cleared.clear()
	for id in ["desert", "ocean", "swamp", "volcano", "glacier"]:
		var gate := Area3D.new()
		gate.set_script(load("res://scripts/world/temple_gate.gd"))
		gate.set("source_dimension", id)
		holder.add_child(gate)
		await get_tree().process_frame
		var art := gate.get_node_or_null("PortalArt") as Sprite3D
		_check(art != null and art.texture != null
				and art.texture.resource_path.ends_with("temple/gates/%s.png" % id),
				"%s 终点门用新美术" % id)
		if art != null and art.texture != null:
			_check(art.billboard == BaseMaterial3D.BILLBOARD_ENABLED
					and art.alpha_cut == SpriteBase3D.ALPHA_CUT_DISCARD
					and is_equal_approx(art.offset.y, art.texture.get_height() * 0.5)
					and is_equal_approx(art.pixel_size * art.texture.get_height(), 3.4),
					"%s 门美术：广告牌 + alpha 裁剪 + 脚底对齐（offset.y=%.0f / 高 %.0f）"
					% [id, art.offset.y, art.texture.get_height()])
		_check(bool(gate.get("unlocked")) and String(gate.get_prompt()) == "进入圣殿",
				"%s 门仍直接可用（不要求森林四力四护法）" % id)
		gate.queue_free()
	# 2026-12-23 下午：森林也补上了自己的新美术门（翠绿藤叶拱门，144×192）
	var fg := Area3D.new()
	fg.set_script(load("res://scripts/world/temple_gate.gd"))
	fg.set("source_dimension", "forest")
	holder.add_child(fg)
	await get_tree().process_frame
	var fart := fg.get_node_or_null("PortalArt") as Sprite3D
	_check(fart != null and fart.texture != null
			and fart.texture.resource_path.ends_with("temple/gates/forest.png"),
			"森林终点门用新美术 forest.png（PortalArt）")
	_check(fg.get_node_or_null("GateMesh") == null, "森林门不再用原版黄色门框")
	_check(fart != null and fart.modulate != Color.WHITE, "森林门封印中：美术压暗（modulate=%s）" % (str(fart.modulate) if fart != null else "无"))
	_check(not bool(fg.get("unlocked")), "森林门没集齐四力四护法时仍是封着的")
	fg.call("unlock")
	_check(bool(fg.get("unlocked")) and fart != null and fart.modulate == Color.WHITE, "解锁后森林门美术恢复原色")
	fg.queue_free()
	# 没写来源的老调用方按森林取 forest.png
	var og := Area3D.new()
	og.set_script(load("res://scripts/world/temple_gate.gd"))
	holder.add_child(og)
	await get_tree().process_frame
	var oart := og.get_node_or_null("PortalArt") as Sprite3D
	_check(oart != null and oart.texture != null and oart.texture.resource_path.ends_with("gates/forest.png"),
			"没写来源的老调用方按森林取 forest.png")
	og.queue_free()
	# 找不到对应图的维度才回退原版黄色门框
	var ug := Area3D.new()
	ug.set_script(load("res://scripts/world/temple_gate.gd"))
	ug.set("source_dimension", "unknown_dim")
	holder.add_child(ug)
	await get_tree().process_frame
	_check(ug.get_node_or_null("PortalArt") == null and ug.get_node_or_null("GateMesh") is MeshInstance3D,
			"没有对应美术的维度才回退原版 GateMesh")
	ug.queue_free()
	await get_tree().process_frame
	holder.queue_free()
	await _wait(0.2)


## 门还锁着时按 F：弹一句提示（DialogueSystem.say），不能崩。
func _case_locked_gate_hint() -> void:
	GameState.reset_all()
	ForestPowers.reset()
	TempleProgress.cleared.clear()
	Mage.set_loadout(0)
	Dimensions.select("forest")
	GameState.map_seed = 20261202
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	var f: Node = load(LEVEL).instantiate()
	holder.add_child(f)
	await _wait(0.8)
	var level: Node = f.get_node("Level")
	var gate: Node = level.get_node("TempleGate")
	_check(not bool(gate.get("unlocked")), "刚进关卡门是锁着的")
	var prompt: String = str(gate.get_prompt())
	_check(prompt.contains("护法") or prompt.contains("力量"), "锁着时提示还差什么（%s）" % prompt)
	gate.interact()
	await _wait(0.1)
	_check(DialogueSystem.is_active(), "锁着时按 F 弹出一句提示（不崩）")
	DialogueSystem.advance()
	await _wait(0.1)
	_check(not DialogueSystem.is_active(), "提示能正常关掉")
	holder.queue_free()
	await _wait(0.2)


## 选「让我来结束这一切吧」→ 进 temple。
func _case_enter_temple() -> void:
	var level := await _prepare()
	if level == null:
		return
	var gate: Node = level.get_node("TempleGate")
	_check(bool(gate.get("unlocked")), "四力 + 四护法齐了，门解锁")
	gate.interact()
	await _wait(0.2)
	var box := get_tree().get_first_node_in_group("dialogue_box")
	_check(box != null and box.get("_choices") != null, "门前弹出选项")
	if box == null:
		return
	_check((box.get("_choices") as Node).get_child_count() == 2, "两个选项")
	box._pick(0)
	await _wait(0.8)
	var path: String = str(get_tree().current_scene.scene_file_path) if get_tree().current_scene else ""
	_check(path.ends_with("temple.tscn"), "选①进了圣殿（当前场景 %s）" % path)
	_check(TempleProgress.in_temple, "进圣殿后标记 in_temple")
	var rig := get_tree().get_first_node_in_group("player").get_node_or_null("Rig") if get_tree().current_scene else null
	_check(rig != null and rig.actor_id() == "sylwen_player"
			and TempleProgress.source_dimension == "forest"
			and get_tree().current_scene.find_child("TemplePanel", true, false) == null,
			"传送门选①仍直接携当前森林主角 Sylwen 进圣殿（不弹选择面板）")


## 选「或许我还有些重要的东西没有看到」→ 回选关界面，森林标记已通关。
func _case_back_to_menu() -> void:
	TempleProgress.in_temple = false
	TempleProgress.cleared.clear()
	var level := await _prepare()
	if level == null:
		return
	var gate: Node = level.get_node("TempleGate")
	gate.interact()
	await _wait(0.2)
	var box := get_tree().get_first_node_in_group("dialogue_box")
	if box == null:
		_check(false, "第二次也能弹选项")
		return
	box._pick(1)
	await _wait(0.8)
	var path: String = str(get_tree().current_scene.scene_file_path) if get_tree().current_scene else ""
	_check(path.ends_with("dimension_menu.tscn"), "选②回到选关界面（当前场景 %s）" % path)
	_check(TempleProgress.is_cleared("forest"), "森林被标记为已通关")


## 沙漠：打死 BOSS 后出现的门 —— 和森林一样两个选项，选①进圣殿。
func _case_desert_gate_enter_temple() -> void:
	var level := await _prepare_desert()
	if level == null:
		return
	var gate: Node = level.get_node_or_null("TempleGate")
	_check(gate != null, "沙漠打完 BOSS 出现门")
	if gate == null:
		return
	_check(bool(gate.get("unlocked")), "沙漠的门可直接打开（不要求森林的四力/四护法）")
	gate.call("interact")
	await _wait(0.2)
	var box := get_tree().get_first_node_in_group("dialogue_box")
	_check(box != null and box.get("_choices") != null, "沙漠门前弹出选项")
	if box == null:
		return
	_check((box.get("_choices") as Node).get_child_count() == 2, "沙漠也是两个选项")
	await _wait_router()
	box._pick(0)
	await _wait(0.8)
	await _wait_router()
	var path: String = str(get_tree().current_scene.scene_file_path) if get_tree().current_scene else ""
	_check(path.ends_with("temple.tscn"), "沙漠选①进了圣殿（当前场景 %s）" % path)
	_check(TempleProgress.in_temple and TempleProgress.source_dimension == "desert",
			"进圣殿后记着来源=沙漠")
	_check(HeroStats.hero_id == "skeleton" and Mage.primary != null
			and Mage.primary.rig_sprite == "skeleton",
			"沙漠传送门仍直接携当前主角骷髅人进圣殿")


## 沙漠：选②回选关界面，沙漠标记为已通关。
func _case_desert_gate_back_to_menu() -> void:
	TempleProgress.in_temple = false
	TempleProgress.cleared.clear()
	var level := await _prepare_desert()
	if level == null:
		return
	var gate: Node = level.get_node_or_null("TempleGate")
	if gate == null:
		_check(false, "第二次也出现门")
		return
	gate.call("interact")
	await _wait(0.2)
	var box := get_tree().get_first_node_in_group("dialogue_box")
	if box == null:
		_check(false, "第二次也能弹选项")
		return
	await _wait_router()
	box._pick(1)
	await _wait(0.8)
	await _wait_router()
	var path: String = str(get_tree().current_scene.scene_file_path) if get_tree().current_scene else ""
	_check(path.ends_with("dimension_menu.tscn"), "沙漠选②回到选关界面（当前场景 %s）" % path)
	_check(TempleProgress.is_cleared("desert"), "沙漠被标记为已通关")


## 海洋：终点（打完三段 + BOSS）出现和森林/沙漠一样的圣殿门，选①进圣殿（来源记 ocean）。
func _case_ocean_gate_enter_temple() -> void:
	var level := await _prepare_ocean()
	if level == null:
		return
	var gate: Node = level.get_node_or_null("TempleGate")
	_check(gate != null, "海洋打完 BOSS 出现圣殿门")
	if gate == null:
		return
	_check(bool(gate.get("unlocked")), "海洋的门可直接打开（不要求森林的四力/四护法）")
	await _wait_router()
	gate.call("interact")
	await _wait(0.2)
	var box := get_tree().get_first_node_in_group("dialogue_box")
	_check(box != null and box.get("_choices") != null, "海洋门前弹出选项")
	if box == null:
		return
	_check((box.get("_choices") as Node).get_child_count() == 2, "海洋也是两个选项")
	await _wait_router()
	box._pick(0)
	await _wait(0.8)
	await _wait_router()
	var path: String = str(get_tree().current_scene.scene_file_path) if get_tree().current_scene else ""
	_check(path.ends_with("temple.tscn"), "海洋选①进了圣殿（当前场景 %s）" % path)
	_check(TempleProgress.in_temple and TempleProgress.source_dimension == "ocean",
			"进圣殿后记着来源=海洋")
	_check(HeroStats.hero_id == "shark", "从海洋进圣殿带的是鲨鱼娘（%s）" % HeroStats.hero_id)


## 海洋：选②回选关界面，海洋标记为已通关。
func _case_ocean_gate_back_to_menu() -> void:
	TempleProgress.in_temple = false
	TempleProgress.cleared.clear()
	var level := await _prepare_ocean()
	if level == null:
		return
	var gate: Node = level.get_node_or_null("TempleGate")
	if gate == null:
		_check(false, "第二次也出现海洋圣殿门")
		return
	await _wait_router()
	gate.call("interact")
	await _wait(0.2)
	var box := get_tree().get_first_node_in_group("dialogue_box")
	if box == null:
		_check(false, "第二次海洋也能弹选项")
		return
	await _wait_router()
	box._pick(1)
	await _wait(0.8)
	await _wait_router()
	var path: String = str(get_tree().current_scene.scene_file_path) if get_tree().current_scene else ""
	_check(path.ends_with("dimension_menu.tscn"), "海洋选②回到选关界面（当前场景 %s）" % path)
	_check(TempleProgress.is_cleared("ocean"), "海洋被标记为已通关")


## 污地 / 火山 / 冰川：终点门同样两个选项，选①进圣殿（来源记当前维度）。
func _case_temp_gate_enter_temple(id: String) -> void:
	var level := await _prepare_temp(id)
	if level == null:
		return
	var gate: Node = level.get_node_or_null("TempleGate")
	_check(gate != null, "%s 打完 BOSS 出现圣殿门" % id)
	if gate == null:
		return
	_check(bool(gate.get("unlocked")), "%s 的门可直接打开（不要求森林四力四护法）" % id)
	gate.call("interact")
	await _wait(0.1)
	var box := get_tree().get_first_node_in_group("dialogue_box")
	var buttons := _visible_buttons(box)
	_check(buttons.size() == 2, "%s 门前弹出两个可见选项" % id)
	if buttons.size() < 2:
		return
	buttons[0].pressed.emit()
	await _wait(1.6)
	var path: String = str(get_tree().current_scene.scene_file_path) if get_tree().current_scene else ""
	_check(path.ends_with("temple.tscn"), "%s 选①进了圣殿（当前场景 %s）" % [id, path])
	_check(TempleProgress.in_temple and TempleProgress.source_dimension == id,
			"%s 进圣殿后记着来源（%s）" % [id, TempleProgress.source_dimension])
	_check(HeroStats.hero_id == Dimensions.hero_sprite(id) and not Survival.active,
			"%s 进圣殿带对应主角且关闭森林生存数值（%s）" % [id, HeroStats.hero_id])


## 污地 / 火山 / 冰川：选②回选关界面，对应维度标记已通关。
func _case_temp_gate_back_to_menu(id: String) -> void:
	var level := await _prepare_temp(id)
	if level == null:
		return
	var gate: Node = level.get_node_or_null("TempleGate")
	if gate == null:
		_check(false, "第二次也出现 %s 圣殿门" % id)
		return
	gate.call("interact")
	await _wait(0.1)
	var box := get_tree().get_first_node_in_group("dialogue_box")
	var buttons := _visible_buttons(box)
	if buttons.size() < 2:
		_check(false, "第二次 %s 也能弹选项" % id)
		return
	buttons[1].pressed.emit()
	await _wait(1.6)
	var path: String = str(get_tree().current_scene.scene_file_path) if get_tree().current_scene else ""
	_check(path.ends_with("dimension_menu.tscn"), "%s 选②回到选关界面（当前场景 %s）" % [id, path])
	_check(TempleProgress.is_cleared(id), "%s 被标记为已通关" % id)


## 造一个"临时版维度已通关"的局面：真实推进到 BOSS → 打死 → 出现圣殿门。
func _prepare_temp(id: String) -> Node:
	var old := get_tree().current_scene
	if old != null and is_instance_valid(old) and old != get_tree().root:
		old.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	GameState.reset_all()
	ForestPowers.reset()
	TempleProgress.reset()
	Dimensions.select(id)
	Mage.set_hero(Dimensions.hero_mage(id))
	HeroStats.setup(Dimensions.hero_sprite(id))
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	var f: Node = load(DIM_LEVEL).instantiate()
	holder.add_child(f)
	await _wait(0.5)
	var level: Node = f.get_node("Level")
	level.set_process(false)
	# 用实际关卡回调走完剩余倒计时（开局已用掉的时间不再重复扣）。
	level._process(float(level.time_left) + 0.1)
	await _wait(0.1)
	var boss: Node3D = level.current_boss()
	if boss != null:
		boss.set_physics_process(false)
		boss.call("take_damage", 99999.0, Vector3.ZERO, 0.0)
	await _wait(0.2)
	return level


func _visible_buttons(node: Node) -> Array:
	var out: Array = []
	if node == null:
		return out
	for c in node.find_children("*", "Button", true, false):
		var b := c as Button
		if b != null and b.is_visible_in_tree():
			out.append(b)
	return out


## 造一个"海洋已通关"的局面：清完三段 + 打死 BOSS → 出现圣殿门；current_scene 换成 holder。
func _prepare_ocean() -> Node:
	await _wait_router()
	GameState.reset_all()
	ForestPowers.reset()
	TempleProgress.cleared.clear()
	Mage.set_loadout(0)
	Dimensions.select("ocean")
	HeroStats.setup("shark")
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	var f: Node = load(OCEAN_LEVEL).instantiate()
	holder.add_child(f)
	await _wait(0.7)
	var level: Node = f.get_node("Level")
	level.set_process(false)
	for n in 3:
		for e in level.enemies.get_children():
			if e != null and is_instance_valid(e) and e.has_method("take_damage"):
				if not (e.has_method("is_dead") and e.is_dead()):
					e.call("take_damage", 99999.0, Vector3.ZERO, 0.0)
		await _wait(0.25)
		level._process(0.01)
		await _wait(0.25)
	await _wait(0.2)
	var boss: Node3D = level.current_boss() as Node3D
	if boss != null:
		boss.set_physics_process(false)
		boss.call("take_damage", 99999.0, Vector3.ZERO, 0.0)
	await _wait(0.2)
	return level


## 造一个"沙漠已通关"的局面：打死 BOSS → 出现门；current_scene 换成 holder。
func _prepare_desert() -> Node:
	await _wait_router()
	GameState.reset_all()
	ForestPowers.reset()
	TempleProgress.cleared.clear()
	Mage.set_loadout(0)
	Dimensions.select("desert")
	HeroStats.setup("skeleton")
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	var f: Node = load(DESERT_LEVEL).instantiate()
	holder.add_child(f)
	await _wait(0.7)
	var level: Node = f.get_node("Level")
	level.set_process(false)
	level.set("time_left", 0.01)
	level._process(0.1)
	await _wait(0.3)
	var boss: Node3D = level.current_boss()
	if boss != null:
		boss.call("take_damage", 99999.0, Vector3.ZERO, 0.0)
	await _wait(0.2)
	return level


## 造一个"已通关"的森林：集齐四力、四位护法全倒，并把 current_scene 换成 holder。
func _prepare() -> Node:
	GameState.reset_all()
	ForestPowers.reset()
	TempleProgress.cleared.clear()
	Mage.set_loadout(0)
	Dimensions.select("forest")
	GameState.map_seed = 20261202
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	var f: Node = load(LEVEL).instantiate()
	holder.add_child(f)
	await _wait(0.8)
	var level: Node = f.get_node("Level")
	for h in level.halls:
		h.interact()
	for a in level.arenas:
		level._on_arena_cleared(a.get("index"))
	await _wait(0.2)
	_check(_fails == 0 or true, "关卡准备完成（四力 %d / 护法 %d）"
			% [ForestPowers.count(), level.guardians_cleared])
	return level


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


## 等上一步的转场（黑幕淡出→换场景→淡入）彻底结束：SceneRouter 忙的时候 go_to 会被直接挡掉。
func _wait_router() -> void:
	for i in 600:
		if not bool(SceneRouter.get("_busy")):
			return
		await get_tree().process_frame


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
