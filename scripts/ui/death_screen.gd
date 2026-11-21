extends CanvasLayer
## 死亡结算。
##
## 血条归零 → 冻住整局 → 弹出这块面板，报一下这局打到哪，
## 然后给两条路：**回存档点**和**回维度界面**。
##
## 回哪去由「有没有存档点」决定：
##   * 有存档点（去过小镇）→ 读回存档点，复活在小镇。
##     **等级会回滚到上次进小镇那一刻** —— 这一关里升的级不作数。
##   * 没有（第一关就是梦）→ 重开本关。
##
## 回存档点不是重新选角色 —— 存档里就带着出战组合。

const PANEL_SIZE := Vector2(520, 400)
## 存档点在小镇，所以「复活」就是回这里。
const TOWN_SCENE := "res://scenes/town/town.tscn"

var _panel: Control = null
## 整块界面（灰 + 面板）。要藏就整块藏，不能只藏面板 ——
## 灰和面板是兄弟节点，只藏面板的话那层灰会一直糊在游戏画面上。
var _root: Control = null
var _stats: VBoxContainer = null
var _restart_button: Button = null
## 已经选过了，别再响应第二次（按钮和快捷键会同时触发）。
var _done: bool = false


func _ready() -> void:
	add_to_group("modal_ui")
	_build()
	EventBus.player_died.connect(_on_player_died)
	_root.visible = false


## 结算界面开着的时候，暂停界面不该再弹出来。
func is_modal_open() -> bool:
	return _root.visible


func _on_player_died() -> void:
	_done = false
	_refresh_stats()
	_root.visible = true
	# 冻住整局：怪停下、输入失效，只有这块面板还活着（process_mode = ALWAYS）。
	get_tree().paused = true
	_restart_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not _root.visible or _done:
		return
	if event.is_action_pressed("ui_accept"):
		# 顺序不能反：下面两个都会换场景，换完 get_viewport() 就是 null 了。
		get_viewport().set_input_as_handled()
		_respawn()
	elif event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		_to_menu()


## 回存档点（小镇）；没有存档点就重开这一关。
func _respawn() -> void:
	if _done:
		return
	_done = true
	_resume()
	if SaveSystem.has_save():
		# 读回存档点：等级、经验、法师组合、魔法书全部回滚到那一刻。
		SaveSystem.load_game()
		get_tree().change_scene_to_file(TOWN_SCENE)
	else:
		get_tree().change_scene_to_file(Dimensions.level_scene())


func _to_menu() -> void:
	if _done:
		return
	_done = true
	_resume()
	get_tree().change_scene_to_file("res://scenes/ui/dimension_menu.tscn")


## 换场景之前必须解除暂停，不然新场景一进去就是冻住的。
func _resume() -> void:
	get_tree().paused = false


func _refresh_stats() -> void:
	for child in _stats.get_children():
		child.queue_free()
	var level := get_tree().get_first_node_in_group("level")
	var elapsed := 0.0
	var phase_text := "探索"
	if level != null:
		# 森林/小镇不是生存关，没有 SURVIVE_TIME/phase；用 get() 探测，避免死亡结算抛错。
		var survive_time: Variant = level.get("SURVIVE_TIME")
		var time_left: Variant = level.get("time_left")
		var phase: Variant = level.get("phase")
		if survive_time != null and time_left != null:
			if phase == 1:      # Phase.BOSS
				elapsed = float(survive_time)
				phase_text = "BOSS 战"
			elif phase == 2:    # Phase.CLEARED
				elapsed = float(survive_time)
				phase_text = "通关后"
			else:
				elapsed = float(survive_time) - float(time_left)
	_add_row("打到这里", phase_text)
	_add_row("存活时间", "%d:%02d" % [int(elapsed) / 60, int(elapsed) % 60])
	# 等级会回滚到存档点，所以直接写清楚掉到几级
	var checkpoint := SaveSystem.checkpoint_level()
	if checkpoint >= 0 and checkpoint != GameState.level:
		_add_row("等级", "Lv.%d → 回到 Lv.%d" % [GameState.level, checkpoint])
	else:
		_add_row("等级", "Lv.%d" % GameState.level)
	_add_row("击杀", "%d 只" % GameState.kills)
	_restart_button.text = ("回到小镇（存档点 Lv.%d）" % checkpoint) if checkpoint >= 0 \
			else "重新开始本关（还没有存档点）"


func _add_row(label: String, value: String) -> void:
	var row := HBoxContainer.new()
	var left := Label.new()
	left.text = label
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_font_size_override("font_size", 20)
	left.add_theme_color_override("font_color", Color(0.72, 0.70, 0.80))
	row.add_child(left)
	var right := Label.new()
	right.text = value
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_theme_font_size_override("font_size", 22)
	right.add_theme_color_override("font_color", Color(1.0, 0.92, 0.78))
	row.add_child(right)
	_stats.add_child(row)


func _build() -> void:
	_root = Control.new()
	_root.anchor_right = 1.0
	_root.anchor_bottom = 1.0
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var dim := ColorRect.new()
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	dim.color = Color(0.04, 0.03, 0.06, 0.72)
	# 灰只负责压暗，别抢鼠标。
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	_panel = Control.new()
	_panel.anchor_left = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -PANEL_SIZE.x * 0.5
	_panel.offset_top = -PANEL_SIZE.y * 0.5
	_panel.offset_right = PANEL_SIZE.x * 0.5
	_panel.offset_bottom = PANEL_SIZE.y * 0.5
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(_panel)

	var frame := PanelContainer.new()
	frame.anchor_right = 1.0
	frame.anchor_bottom = 1.0
	frame.add_theme_stylebox_override("panel", _frame_style())
	_panel.add_child(frame)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 34)
	margin.add_theme_constant_override("margin_right", 34)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 26)
	frame.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	var title := Label.new()
	title.text = "你倒下了"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(1.0, 0.55, 0.5))
	title.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.08))
	title.add_theme_constant_override("outline_size", 10)
	column.add_child(title)

	var hint := Label.new()
	hint.text = "这一局的战绩"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.68, 0.66, 0.76))
	column.add_child(hint)

	_stats = VBoxContainer.new()
	_stats.add_theme_constant_override("separation", 6)
	column.add_child(_stats)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)

	_restart_button = _make_button("回到小镇", Color(0.36, 0.24, 0.46))
	_restart_button.pressed.connect(_respawn)
	column.add_child(_restart_button)

	var menu_button := _make_button("回维度界面（重选维度）", Color(0.22, 0.20, 0.30))
	menu_button.pressed.connect(_to_menu)
	column.add_child(menu_button)

	var key_hint := Label.new()
	key_hint.text = "Enter 继续　Esc 回维度界面"
	key_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_hint.add_theme_font_size_override("font_size", 12)
	key_hint.add_theme_color_override("font_color", Color(0.58, 0.56, 0.66))
	column.add_child(key_hint)


func _make_button(text: String, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 46.0)
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_stylebox_override("normal", _button_style(color))
	button.add_theme_stylebox_override("hover", _button_style(color.lightened(0.18)))
	button.add_theme_stylebox_override("pressed", _button_style(color.lightened(0.32)))
	button.add_theme_stylebox_override("focus", _button_style(color.lightened(0.12)))
	return button


func _frame_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.08, 0.14, 0.97)
	style.border_color = Color(0.62, 0.42, 0.55, 0.9)
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	return style


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(1, 1, 1, 0.35)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	return style
