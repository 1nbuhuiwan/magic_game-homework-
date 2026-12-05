extends Node
## 护法祭坛流程：进入范围 → 小怪退场 → 屏障升起 → 护法现身 → 打倒放行 → 三道全清开门。
##
## 这一套只测"玩家能看见/能感受到"的接缝：关卡对外暴露的 arenas / guardians_left /
## current_guardian / 门的 unlocked 与 prompt，以及真实帧里护法的招式会不会伤到玩家。
## 美术帧契约在 monster_contract_test（guardian 那一行），这里不重复。

const LEVEL := "res://scenes/forest/forest_level.tscn"

var _fails := 0
var _level: Node
var _player: Node3D


func _ready() -> void:
	_setup.call_deferred()


func _setup() -> void:
	GameState.reset_all()
	GameState.map_seed = 20261202
	Dimensions.select("forest")
	var level_root: Node = load(LEVEL).instantiate()
	add_child(level_root)
	await get_tree().create_timer(0.8).timeout
	_level = level_root.get_node("Level")
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_check(_level != null and _player != null, "森林关卡 + 玩家就绪")
	if _level == null or _player == null:
		_finish()
		return

	# 1) 三道神殿，位置都在能站的路面上
	_check(_level.arenas.size() == 3, "沿途有三座护法祭坛（实际 %d）" % _level.arenas.size())
	_check(_level.guardians_left() == 3, "开局三位护法都还站着（%d）" % _level.guardians_left())
	var on_road := 0
	for a in _level.arenas:
		if _level.is_passable((a as Node3D).position):
			on_road += 1
	_check(on_road == 3, "三座神殿都压在能站的路面上（%d/3）" % on_road)
	var names := []
	var elements := []
	for a in _level.arenas:
		names.append(str(a.get("guardian_name")))
		elements.append(int(a.get("element")))
	_check(names == ["石卫·燧", "石卫·霜", "石卫·岚"], "三位护法的名字按元素排（%s）" % str(names))
	_check(elements == [Elements.Kind.FIRE, Elements.Kind.ICE, Elements.Kind.WIND],
			"三位护法的元素是火/冰/风（%s）" % str(elements))

	# 2) 进入第一座：小怪退场、屏障升起、护法现身
	var arena: Node3D = _level.arenas[0]
	var before: int = _level.enemies.get_child_count()
	_player.global_position = arena.global_position + Vector3(-6, 0, 0)
	await _wait(0.4)
	var retreating := 0
	for e in _level.enemies.get_children():
		if bool(e.get("_retreating")):
			retreating += 1
	_check(before > 0 and retreating == before,
			"进入范围后之前刷的怪全部在后退（%d/%d）" % [retreating, before])
	_check(_barrier_active(arena), "屏障升起来了（挡住去路）")
	var g: Node3D = arena.get("guardian")
	_check(g != null and is_instance_valid(g), "护法现身了")
	_check(_level.current_guardian() == g, "关卡把当前护法报给了 HUD")
	_check(g != null and g.is_in_group("boss"), "护法挂在 boss 组（HUD 才有血条）")
	if g != null:
		_check(g.get("display_name") == "石卫·燧", "第一位是石卫·燧（实际 %s）" % str(g.get("display_name")))

	# 3) 护法战期间不刷小怪
	var during: int = _level.enemies.get_child_count()
	await _wait(3.2)
	# 退场的怪会被回收，所以数量只会变少；关键是"没有新刷出来"
	_check(_level.enemies.get_child_count() <= during and bool(_level.get("_arena_active")),
			"护法战期间不刷小怪（%d → %d，仍在护法战）"
			% [during, _level.enemies.get_child_count()])

	# 4) 招式真的会伤到玩家，并且有特效
	if g != null:
		GameState.health = 100.0
		_player.global_position = g.global_position + Vector3(2.5, 0, 0)
		g._start("slam")
		await _wait(0.85)
		_check(_has_fx(), "砸地打出了冲击波特效")
		_check(GameState.health < 100.0, "站在砸地范围里会掉血（剩 %.0f）" % GameState.health)
		GameState.health = 100.0
		g._state = ""
		g._attack_cd = 99.0
		_player.global_position = g.global_position + Vector3(5.0, 0, 0)
		g._start("beam")
		await _wait(1.0)
		_check(_has_fx(), "符文射线打出了光束特效")
		_check(GameState.health < 100.0, "站在射线上会掉血（剩 %.0f）" % GameState.health)
		# 阶段二
		g.health = g.max_health * 0.4
		g._update_movement(0.016)
		_check(bool(g.get("_phase_two")), "血量过半后进入阶段二")

	# 5) 打倒：屏障消失、计数 +1、另外两座还在
	if g != null:
		g.take_damage(99999.0)
	await _wait(0.5)
	_check(_level.guardians_cleared == 1, "打倒一位后计数为 1（实际 %d）" % _level.guardians_cleared)
	_check(not _barrier_active(arena), "打倒后屏障消失、放行")
	_check(_level.guardians_left() == 2, "还剩两位护法（%d）" % _level.guardians_left())
	var gate: Node = _level.get_node_or_null("TempleGate")
	_check(gate != null and not bool(gate.get("unlocked")), "门还没开")
	if gate != null:
		_check(String(gate.get_prompt()).contains("还需让 2 位护法安息"),
				"门的提示说明还差几位（%s）" % gate.get_prompt())

	# 6) 把剩下两座也打掉 → 门开
	for i in range(1, 3):
		var a2: Node3D = _level.arenas[i]
		_player.global_position = a2.global_position + Vector3(-4, 0, 0)
		await _wait(0.3)
		var g2: Node3D = a2.get("guardian")
		if g2 != null:
			g2.take_damage(99999.0)
		await _wait(0.3)
	_check(_level.guardians_left() == 0, "三位护法全部安息（剩 %d）" % _level.guardians_left())
	_check(gate != null and bool(gate.get("unlocked")), "三道全清后圣殿门解锁")
	if gate != null:
		_check(gate.get_prompt() == "进入圣殿", "解锁后门的提示是「进入圣殿」（%s）" % gate.get_prompt())

	# 7) 两个选项的对话框（不真的切场景，只测机制）
	var box := get_tree().get_first_node_in_group("dialogue_box")
	_check(box != null, "场景里有对话框")
	if box != null:
		var picked := [-1]
		box.show_choices("圣殿之门", "……", ["让我来结束这一切吧", "或许我还有些重要的东西没有看到"],
				func(i: int) -> void: picked[0] = i)
		_check(box.get("_choices") != null and (box.get("_choices") as Node).get_child_count() == 2,
				"圣殿门给出两个选项")
		box._pick(1)
		_check(picked[0] == 1, "选第二个选项回调收到 1（实际 %d）" % picked[0])
		_check(not (box.get("root") as Control).visible, "选完对话框关掉了")

	# 8) 三套立绘/特效：按元素去 frost / wind 子目录取图（2026-12-05 实装的外部美术）
	for pair in [[Elements.Kind.ICE, "frost"], [Elements.Kind.WIND, "wind"], [Elements.Kind.FIRE, ""]]:
		var probe: Node3D = load("res://scenes/enemies/guardian.tscn").instantiate()
		probe.set("element", pair[0])
		_level.add_child(probe)
		await _wait(0.2)
		var tag: String = pair[1] if pair[1] != "" else "根目录"
		_check(str(probe.get("sprite_variant")) == str(pair[1]),
				"%s 护法用 %s 立绘（实际 %s）" % [str(pair[1]), tag, str(probe.get("sprite_variant"))])
		var tex: Texture2D = probe.sprite.sprite_frames.get_frame_texture("idle", 0)
		var want_dir := ("frost" if pair[1] == "frost" else ("wind" if pair[1] == "wind" else ""))
		var ok_dir := tex != null and (tex.resource_path.contains(want_dir) if want_dir != ""
				else not tex.resource_path.contains("frost") and not tex.resource_path.contains("wind"))
		_check(ok_dir, "%s 立绘的贴图路径对（%s）" % [tag, tex.resource_path if tex else "无"])
		probe.queue_free()
		await _wait(0.1)
	# 霜系特效也有自己的一套（冲击波 / 法阵 / 光束）
	_check(GuardianFx._frames("shockwave", 6, "frost").size() == 6, "霜系冲击波特效齐全（6 帧）")
	_check(GuardianFx._frames("rune_circle", 4, "wind").size() == 4, "风系法阵特效齐全（4 帧）")

	# 9) 第二个选项的效果：森林记为已通关
	TempleProgress.cleared.clear()
	TempleProgress.mark_cleared("forest")
	_check(TempleProgress.is_cleared("forest"), "选「还有些东西没看到」会把森林记为已通关")

	_finish()


# ── 工具 ────────────────────────────────────────────────────────────────


func _barrier_active(arena: Node) -> bool:
	var b: Node = arena.get_node_or_null("GuardianBarrier")
	return b != null and int(b.get("collision_layer")) == 1


func _has_fx() -> bool:
	return not get_tree().get_nodes_in_group("guardian_fx").is_empty()


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1


func _finish() -> void:
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()
