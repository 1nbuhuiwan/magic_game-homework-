extends Control
## 两个选人界面的交互层。
##
## 背景直接用了参考图（`assets/sprites/ui/ref_*.png`），排版和参考图一模一样，
## 所以这里不画控件，只在图上盖一层透明按钮，位置按**归一化坐标**给。
## 因为背景是拉伸铺满的，归一化坐标在任意窗口尺寸下都对得上。
##
## ⚠️ 参考图是商业游戏的截图，只当本地原型的临时素材用，发布前必须换掉。

## 主界面：四张卡片的矩形（x, y, 宽, 高 都是占全屏的比例）。
const PRIMARY_CARDS := [
	Rect2(0.027, 0.19, 0.220, 0.70),
	Rect2(0.271, 0.19, 0.220, 0.70),
	Rect2(0.514, 0.19, 0.220, 0.70),
	Rect2(0.757, 0.19, 0.220, 0.70),
]

## 祝福界面：房间里五个人的站位，最后一个是"开始"。
## 第二项是法师在 Mage.all 里的下标，-1 表示修女（不携带祝福）。
const BLESSING_SPOTS := [
	{"rect": Rect2(0.054, 0.078, 0.156, 0.495), "mage": 1},   # 蓝袍：霜寒
	{"rect": Rect2(0.127, 0.425, 0.166, 0.443), "mage": 2},   # 绿袍：疾风
	{"rect": Rect2(0.381, 0.243, 0.205, 0.556), "mage": 0},   # 红袍：炎狱
	{"rect": Rect2(0.552, 0.252, 0.137, 0.468), "mage": -1},  # 修女：祈祷，不带祝福
	{"rect": Rect2(0.732, 0.295, 0.156, 0.504), "mage": 3},   # 紫袍：暗影
]
const START_RECT := Rect2(0.361, 0.828, 0.269, 0.140)

@export_enum("primary", "blessing") var kind: String = "primary"

var _blessing_pick: int = -1     # 选中的站位下标
var _highlight: Panel = null


func _ready() -> void:
	if kind == "primary":
		_build_primary()
	else:
		_build_blessing()


func _build_primary() -> void:
	for i in PRIMARY_CARDS.size():
		_add_hitbox(PRIMARY_CARDS[i], func() -> void: _pick_primary(i))


func _build_blessing() -> void:
	_highlight = Panel.new()
	_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_highlight.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.86, 0.4, 0.16)
	style.border_width_left = 5
	style.border_width_top = 5
	style.border_width_right = 5
	style.border_width_bottom = 5
	style.border_color = Color(1.0, 0.88, 0.45, 0.95)
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_right = 10
	style.corner_radius_bottom_left = 10
	_highlight.add_theme_stylebox_override("panel", style)
	add_child(_highlight)

	for i in BLESSING_SPOTS.size():
		_add_hitbox(BLESSING_SPOTS[i]["rect"], func() -> void: _pick_blessing(i))
	_add_hitbox(START_RECT, _start_game)


## 盖一个透明按钮。位置用锚点表达，所以背景拉伸时它跟着一起变。
func _add_hitbox(rect: Rect2, action: Callable) -> void:
	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.anchor_left = rect.position.x
	button.anchor_top = rect.position.y
	button.anchor_right = rect.position.x + rect.size.x
	button.anchor_bottom = rect.position.y + rect.size.y
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover", _hover_box())
	button.add_theme_stylebox_override("pressed", _hover_box())
	button.pressed.connect(action)
	add_child(button)


func _hover_box() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.1)
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.border_color = Color(1, 1, 1, 0.55)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_right = 8
	style.corner_radius_bottom_left = 8
	return style


func _pick_primary(index: int) -> void:
	# 先只定主魔法师，祝福留到下一步。
	Mage.set_loadout(index, -1)
	get_tree().change_scene_to_file("res://scenes/ui/blessing_menu.tscn")


func _pick_blessing(index: int) -> void:
	_blessing_pick = index
	var rect: Rect2 = BLESSING_SPOTS[index]["rect"]
	_highlight.position = Vector2(rect.position.x * size.x, rect.position.y * size.y)
	_highlight.size = Vector2(rect.size.x * size.x, rect.size.y * size.y)
	_highlight.visible = true


func _start_game() -> void:
	if _blessing_pick < 0:
		# 没挑就默认不携带祝福
		Mage.set_loadout(Mage.primary_index, -1)
	else:
		Mage.set_loadout(Mage.primary_index, BLESSING_SPOTS[_blessing_pick]["mage"])
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if kind == "blessing" and event.is_action_pressed("cancel"):
		# 先标记已处理再换场景：换场景会把当前节点立刻摘下来。
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
