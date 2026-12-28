extends Node
## 键位契约：`project.godot` 的 InputMap 必须和 README「操作」表、HANDOFF 的键位口径一致。
##
## 为什么值得一条测试：键位是玩家唯一能"看见"的接口。改键位忘了改表，或者改表忘了改键位，
## 表现都是"按键没反应"，而且只有人肉玩到才会发现。这里把口径钉成可执行断言：
##   1. 每个动作都在，绑的键就是表里写的；
##   2. 没有两个动作抢同一个键（冲突）；
##   3. 没有表里没写的动作（改过名之后留下的僵尸动作）。
##
## 改键位的正确姿势：先改这里的 EXPECTED 表（红），再改 project.godot（绿），
## 最后同步 README 表 —— 三步缺一不可。

const EXPECTED := {
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"interact": [KEY_F],
	"cancel": [KEY_ESCAPE],
	"dodge": [KEY_SHIFT],
	"skill_priest": [KEY_N],
	"skill_warrior": [KEY_M],
	"skill_hero": [KEY_I],
	"skill_mage": [KEY_O],
	"scroll_cast": [KEY_K],
	"elemental_attack": [KEY_J],
	"hero_skill": [KEY_Q],
	"book_wheel": [KEY_R],
	"book_bag": [KEY_B],
	"switch_guardian": [KEY_TAB],
}

var _fails := 0


func _ready() -> void:
	_check_actions_exist()
	_check_bindings()
	_check_conflicts()
	_check_no_stray_actions()
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()


## 表里每个动作都必须在 InputMap 里。
func _check_actions_exist() -> void:
	for action in EXPECTED:
		_check(InputMap.has_action(action), "动作 %s 存在" % action)


## 每个动作绑的物理键，和表里完全一致（顺序无关）。
func _check_bindings() -> void:
	for action in EXPECTED:
		if not InputMap.has_action(action):
			continue
		var got := _keys_of(action)
		var want: Array = EXPECTED[action]
		got.sort()
		var sorted_want := want.duplicate()
		sorted_want.sort()
		_check(got == sorted_want,
				"%s = %s（实际 %s）" % [action, _keys_text(want), _keys_text(got)])


## 同一个键不能绑两个动作（否则按一下会同时触发两件事）。
func _check_conflicts() -> void:
	var owner := {}
	var clash: Array = []
	for action in InputMap.get_actions():
		if not EXPECTED.has(action):
			continue
		for key in _keys_of(action):
			if owner.has(key) and owner[key] != action:
				clash.append("%s ⇄ %s" % [owner[key], action])
			owner[key] = action
	_check(clash.is_empty(), "没有两个动作抢同一个键（冲突：%s）" % ", ".join(clash))


## 反向：InputMap 里不该有表外的动作，否则说明动作改名后留了僵尸。
func _check_no_stray_actions() -> void:
	var stray: Array = []
	for action in InputMap.get_actions():
		if not EXPECTED.has(action) and not str(action).begins_with("ui_"):
			stray.append(str(action))
	_check(stray.is_empty(), "没有表外的僵尸动作（多余：%s）" % ", ".join(stray))


## 一个动作绑的物理键（只算键盘；手柄键不参与这条契约）。
func _keys_of(action: String) -> Array:
	var keys: Array = []
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			var k: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
			if k != 0:
				keys.append(k)
	return keys


func _keys_text(keys: Array) -> String:
	var names: Array = []
	for k in keys:
		names.append(OS.get_keycode_string(k))
	return "/".join(names)


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
