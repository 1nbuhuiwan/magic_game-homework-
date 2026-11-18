extends Node
## 调试模式自测：代码、场景清单、路径存在、启用/退出。

var _fails := 0


func _ready() -> void:
	_check(DebugMode.CODE == "114514", "启动代码 114514")
	_check(DebugMode.SCENES.size() == 12, "场景数量 12")
	for e in DebugMode.SCENES:
		_check(ResourceLoader.exists(str(e["path"])), "场景存在 " + str(e["id"]))
	_check(not DebugMode.try_code("111111"), "错误代码不启用")
	_check(DebugMode.try_code("114514"), "正确代码启用")
	_check(DebugMode.enabled, "enabled = true")
	DebugMode.set_enabled(false)
	_check(not DebugMode.enabled, "可退出调试")

	for ch in "114514":
		var e := InputEventKey.new()
		e.pressed = true
		e.keycode = KEY_0 + int(ch)
		DebugMode._input(e)
	_check(DebugMode.enabled, "键盘序列 114514")
	DebugMode.set_enabled(false)

	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
