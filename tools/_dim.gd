extends Node
## 临时自检：维度选择界面 + 分流（森林走选人、其余直接进游戏）。
const MENU := "res://scenes/ui/dimension_menu.tscn"
var frames := 0
var _menu: Node

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	_menu = load(MENU).instantiate()
	get_tree().root.add_child(_menu)
	get_tree().current_scene = _menu

func _check(label: String, ok: bool) -> void:
	print("TEST %s  %s" % ["PASS" if ok else "FAIL", label])

func _process(_d: float) -> void:
	frames += 1
	if frames == 20:
		get_viewport().get_texture().get_image().save_png("res://docs/dimension_menu.png")
		print("[截图] docs/dimension_menu.png")
	elif frames == 25:
		_check("一共 9 个维度（实际 %d）" % Dimensions.ALL.size(),
				Dimensions.ALL.size() == 9)
		_check("圣殿锁着，选不进去", Dimensions.select("temple").is_empty())
		_check("森林要选两次角色", Dimensions.select("forest") and
				Dimensions.needs_hero_pick())
		_check("沙漠不用选角色", Dimensions.select("desert") and
				not Dimensions.needs_hero_pick())
		var d := Dimensions.to_dict()
		Dimensions.current_id = "forest"
		Dimensions.from_dict(d)
		_check("存档往返记住维度（%s）" % Dimensions.current_id,
				Dimensions.current_id == "desert")
		print("[分流] 沙漠 → 直接进游戏")
		_menu._enter("desert")
	elif frames == 38:
		_check("沙漠确实直接进了关卡（现在=%s）" % get_tree().current_scene.name,
				get_tree().current_scene.name == "Main")
		get_tree().change_scene_to_file(MENU)
	elif frames == 50:
		_menu = get_tree().current_scene
		print("[分流] 森林 → 选人界面")
		_menu._enter("forest")
	elif frames == 62:
		_check("森林确实走到选人界面（现在=%s）" % get_tree().current_scene.name,
				get_tree().current_scene.name == "MainMenu")
	elif frames == 66:
		get_viewport().get_texture().get_image().save_png("user://_pick_hero.png")
		print("[截图] user://_pick_hero.png")
	elif frames == 70:
		get_tree().quit()
