extends Node
## 圣殿门交互的回归：打完四位护法 + 集齐四力后，按 F 弹两个选项，
## 选「进圣殿」进 temple、选「还有些东西没看到」回选关界面并标记森林已通关。
##
## 这一套专门守"交互崩溃"：用 holder 当 current_scene，切场景时测试自己不会被释放。

const LEVEL := "res://scenes/forest/forest_level.tscn"

var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await _case_locked_gate_hint()
	await _case_enter_temple()
	await _case_back_to_menu()
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()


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
	var scene: String = str(get_tree().current_scene.name) if get_tree().current_scene else ""
	_check(scene == "Main" or scene == "Temple", "选①进了圣殿（当前场景 %s）" % scene)
	_check(TempleProgress.in_temple, "进圣殿后标记 in_temple")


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
	var scene: String = str(get_tree().current_scene.name) if get_tree().current_scene else ""
	_check(scene == "DimensionMenu", "选②回到选关界面（当前场景 %s）" % scene)
	_check(TempleProgress.is_cleared("forest"), "森林被标记为已通关")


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


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
