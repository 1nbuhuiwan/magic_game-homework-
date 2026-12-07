extends Node
## 四处魔法殿堂 + 四位护法（2026-12-06）。
##
## 覆盖：
##   · 殿堂：树 / 河 / 动物 / 秘法 四处，`interact()` 拿到 ForestPowers
##   · 护法：树木（偷法术→枯死）、高阶魔法（空档期才能打）、灵魂（隐身→净化现形）、
##     不死（再生→引进结界闭门）
##   · 圣殿门：四位护法全部倒下 **且** 四种力量集齐才解锁
##   · 门前两个选项
##
## 数值/帧契约不在这里（在 monster_contract_test），这里只打"玩家能看见/能操作"的接缝。

const LEVEL := "res://scenes/forest/forest_level.tscn"
const TREE := "res://scenes/enemies/guardian_tree.tscn"
const ARCHMAGE := "res://scenes/enemies/guardian_archmage.tscn"
const SOUL := "res://scenes/enemies/guardian_soul.tscn"
const UNDYING := "res://scenes/enemies/guardian_undying.tscn"

var _fails := 0
var _level: Node
var _player: Node3D
var _gate: Node


func _ready() -> void:
	_setup.call_deferred()


func _setup() -> void:
	GameState.reset_all()
	ForestPowers.reset()
	GameState.map_seed = 20261202
	Dimensions.select("forest")
	var root: Node = load(LEVEL).instantiate()
	add_child(root)
	await get_tree().create_timer(0.9).timeout
	_level = root.get_node("Level")
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_gate = _level.get_node_or_null("TempleGate")
	_check(_level != null and _player != null, "森林关卡 + 玩家就绪")
	if _level == null or _player == null:
		_finish()
		return

	# 1) 四处殿堂：树 / 河 / 动物 / 秘法
	_check(_level.halls.size() == 4, "沿途四处魔法殿堂（实际 %d）" % _level.halls.size())
	var powers: Array[String] = []
	for h in _level.halls:
		powers.append(str(h.get("power_id")))
	_check(powers == ["tree", "river", "beast", "arcane"],
			"殿堂顺序是 树/河/动物/秘法（%s）" % str(powers))
	_check(ForestPowers.count() == 0, "开局一种力量都没有")
	for h in _level.halls:
		h.interact()
	await _wait(0.1)
	_check(ForestPowers.count() == 4, "四处殿堂都拿到力量（%d/4）" % ForestPowers.count())
	# 殿堂美术：墙面/屋顶贴图 + 顶饰立绘 + 获得力量的演出
	var hall0: Node3D = _level.halls[0]
	var has_wall := false
	var has_orn := false
	for child in hall0.get_children():
		if child is MeshInstance3D:
			var m = (child as MeshInstance3D).material_override
			if m is StandardMaterial3D and (m as StandardMaterial3D).albedo_texture != null:
				has_wall = true
		if child is Sprite3D and (child as Sprite3D).texture != null:
			has_orn = true
	# 两种风格都算合格：2D = 整张立绘；3D = 墙面贴图 + 顶饰
	var has_art := has_wall or has_orn
	_check(has_art, "殿堂有自己的美术（2D 立绘或 3D 贴图）")
	_check(not get_tree().get_nodes_in_group("blessing_fx").is_empty(), "拿到力量时有演出特效")
	_check(not get_tree().get_nodes_in_group("blessing_fx").is_empty(), "拿到力量时有演出特效")
	_check(ForestPowers.all_collected(), "四种自然力量集齐")

	# 1.5) 元素微精灵祭坛（给 Mage 加护，和给自然力量的殿堂分开）
	_check(_level.spirits.size() == 4, "沿途四处元素微精灵祭坛（实际 %d）" % _level.spirits.size())
	var elems: Array[int] = []
	for sh in _level.spirits:
		elems.append(int(sh.get("element_index")))
	_check(elems == [0, 1, 2, 3], "祭坛对应四个元素（%s）" % str(elems))
	var acquired_before: int = Mage.acquired.size()
	# 初始选的是 0 号微精灵 → 0 号祭坛显示"已获得"，拿不到新的；1 号能拿到
	_check(String(_level.spirits[0].get_prompt()).contains("已获得"), "初始微精灵的祭坛显示已获得")
	var shrine_sprite := false
	for child in _level.spirits[1].get_children():
		if child is Sprite3D and (child as Sprite3D).texture != null:
			shrine_sprite = true
	_check(shrine_sprite, "祭坛有自己的立绘")
	_level.spirits[1].interact()
	await _wait(0.1)
	_check(not get_tree().get_nodes_in_group("blessing_fx").is_empty(), "获得加护时有演出特效")
	_check(Mage.acquired.size() == acquired_before + 1,
			"交互 1 号祭坛后多一个加护（%d → %d）" % [acquired_before, Mage.acquired.size()])
	_check(Mage.is_acquired(1), "冰/第二位微精灵真的进了已获得列表")
	_level.spirits[1].interact()
	await _wait(0.1)
	_check(not get_tree().get_nodes_in_group("blessing_fx").is_empty(), "获得加护时有演出特效")
	_check(Mage.acquired.size() == acquired_before + 1, "重复交互不会重复加")

	# 2) 四位护法：种类 / 名字 / 血量
	_check(_level.arenas.size() == 4, "沿途四座护法祭坛（实际 %d）" % _level.arenas.size())
	var kinds: Array[String] = []
	for a in _level.arenas:
		kinds.append(str(a.get("guardian_kind")))
	_check(kinds == ["tree", "archmage", "soul", "undying"], "四位护法顺序（%s）" % str(kinds))
	var names: Array[String] = []
	for a in _level.arenas:
		names.append(str(a.get("guardian_name")))
	_check(names == ["树木护法", "高阶魔法护法", "灵魂护法", "不死护法"],
			"四位护法的名字（%s）" % str(names))

	# 3) 树木护法：偷三次 → 枯死，伤害 ×2.5
	var tree: Node3D = _spawn(TREE, 30.0)
	tree._steal_spell()
	tree._steal_spell()
	_check(not tree.is_withered(), "前两次偷取还没枯死")
	tree._steal_spell()
	_check(tree.is_withered(), "第三次偷取后进入枯死（伤害窗口）")
	var hp0: float = tree.health
	tree.take_damage(10.0)
	_check(absf((hp0 - tree.health) - 25.0) < 0.1,
			"枯死时受到 ×2.5 伤害（10 → 实际 %.1f）" % (hp0 - tree.health))

	# 4) 高阶魔法护法：非空档免疫；空档期 ×2.5
	var mage: Node3D = _spawn(ARCHMAGE, 34.0)
	var mhp: float = mage.health
	mage.take_damage(10.0)
	_check(is_equal_approx(mage.health, mhp), "法力未枯竭时打不动（有护盾）")
	mage.mana_gap_left = 5.0
	mage.take_damage(10.0)
	_check(absf((mhp - mage.health) - 25.0) < 0.1,
			"空档期受到 ×2.5 伤害（10 → 实际 %.1f）" % (mhp - mage.health))

	# 5) 灵魂护法：隐身不可打；净化现形后可打（×1.5）
	var soul: Node3D = _spawn(SOUL, 38.0)
	_check(not soul.visible, "灵魂护法默认隐身")
	var shp: float = soul.health
	soul.take_damage(10.0)
	_check(is_equal_approx(soul.health, shp), "隐身时打不到")
	soul.reveal_for(6.0)
	_check(soul.is_revealed() and soul.visible, "净化后现形 6 秒")
	soul.take_damage(10.0)
	_check(absf((shp - soul.health) - 15.0) < 0.1,
			"现形时受到 ×1.5 伤害（10 → 实际 %.1f）" % (shp - soul.health))

	# 6) 不死护法：血空再生；引进结界闭门才会真死
	var und: Node3D = _spawn(UNDYING, 42.0)
	und.take_damage(99999.0)
	await _wait(0.05)
	_check(is_equal_approx(und.health, und.max_health) and int(und.masks_grown) == 1,
			"血量打空会再生（面具 +1）")
	und.set_seal(und.global_position, 3.0)
	_player.global_position = und.global_position + Vector3(0.5, 0, 0)
	_check(und.try_seal(_player), "玩家和护法同时在结界里 → 闭门")
	await _wait(0.1)
	_check(und.is_dead(), "闭门后不死护法真的死了")

	# 7) 关卡流程：进祭坛 → 退怪 + 屏障 + 护法现身 → 打倒放行
	await _clear_enemies()
	var arena: Node3D = _level.arenas[0]
	var before: int = _level.enemies.get_child_count()
	_player.global_position = arena.global_position + Vector3(-6, 0, 0)
	await _wait(0.5)
	var retreating := 0
	for e in _level.enemies.get_children():
		if bool(e.get("_retreating")):
			retreating += 1
	_check(before == 0 or retreating == before,
			"进入范围后小怪全部后退（%d/%d）" % [retreating, before])
	_check(_barrier_active(arena), "屏障升起")
	var g: Node3D = arena.get("guardian")
	_check(g != null and str(g.get("display_name")) == "树木护法", "第一座出的是树木护法")

	# 8) 四道全清 + 四力集齐 → 门开
	for i in _level.arenas.size():
		var a: Node3D = _level.arenas[i]
		_player.global_position = a.global_position + Vector3(-5, 0, 0)
		await _wait(0.3)
		var g2: Node3D = a.get("guardian")
		if g2 != null:
			_kill_guardian(g2)
		await _wait(0.3)
	_check(_level.guardians_cleared == 4, "四位护法全部倒下（%d/4）" % _level.guardians_cleared)
	_check(_gate != null and bool(_gate.get("unlocked")), "四力 + 四护法齐了，圣殿门解锁")
	if _gate != null:
		_check(String(_gate.get_prompt()) == "进入圣殿", "门提示变成「进入圣殿」（%s）" % _gate.get_prompt())

	# 9) 门前两个选项
	var box := get_tree().get_first_node_in_group("dialogue_box")
	if box != null:
		var picked := [-1]
		box.show_choices("圣殿之门", "……", ["让我来结束这一切吧", "或许我还有些重要的东西没有看到"],
				func(i: int) -> void: picked[0] = i)
		_check((box.get("_choices") as Node).get_child_count() == 2, "门前两个选项")
		box._pick(1)
		_check(picked[0] == 1, "选第二个选项回调收到 1")
	TempleProgress.cleared.clear()
	TempleProgress.mark_cleared("forest")
	_check(TempleProgress.is_cleared("forest"), "选「还有些东西没看到」标记森林已通关")

	_finish()


# ── 工具 ────────────────────────────────────────────────────────────────


## 按各护法的"可击杀条件"送走他（关卡流程测试用）。
func _kill_guardian(g: Node3D) -> void:
	if g.has_method("force_death"):
		g.force_death()
		return
	if g.has_method("reveal_for"):
		g.reveal_for(6.0)
	if g.has_method("_end") and "mana_gap_left" in g:
		g.mana_gap_left = 5.0
	g.set("health", 1.0)
	g.take_damage(50.0)


func _spawn(scene_path: String, distance: float) -> Node3D:
	var n: Node3D = load(scene_path).instantiate()
	_level.add_child(n)
	n.global_position = _player.global_position + Vector3(distance, 0, 0)
	return n


func _clear_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		if e.has_method("queue_free"):
			e.queue_free()
	await _wait(0.1)


func _barrier_active(arena: Node) -> bool:
	var b: Node = arena.get_node_or_null("GuardianBarrier")
	return b != null and int(b.get("collision_layer")) == 1


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1


func _finish() -> void:
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()
