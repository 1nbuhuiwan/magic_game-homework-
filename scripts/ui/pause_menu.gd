extends CanvasLayer
## 暂停界面（Esc）。
##
## 整局冻住（`SceneTree.paused`），只有这块面板还在跑，所以它必须
## `process_mode = ALWAYS`，不然自己也按不了。
##
## 什么时候不弹：已经死了（结算界面在管）、对话中、背包或转盘开着。
## 这几种情况各自有自己要处理的 Esc，别抢。

const PANEL_SIZE := Vector2(430, 430)

var _root: Control = null
var _header: Label = null
var _status: Label = null
var _resume_button: Button = null
var _open: bool = false


func _ready() -> void:
	_build()
	_root.visible = false


func is_modal_open() -> bool:
	return _open


func _unhandled_input(event: InputEvent) -> void:
	if _open:
		# 暂停中用 F5 / F9 也能存读档
		if event.is_action_pressed("ui_accept"):
			# 交给按钮的默认焦点去处理
			return
		if event is InputEventKey and event.pressed and not event.echo:
			var key := (event as InputEventKey).physical_keycode
			if key == KEY_F5:
				_do_save()
				get_viewport().set_input_as_handled()
				return
			elif key == KEY_F9:
				_do_load()
				get_viewport().set_input_as_handled()
				return
		if event.is_action_pressed("cancel"):
			resume()
			get_viewport().set_input_as_handled()
		return

	if not event.is_action_pressed("cancel"):
		return
	if not _can_pause():
		return        # 让背包 / 对话框自己去处理这个 Esc
	open()
	get_viewport().set_input_as_handled()


## 现在能不能进暂停。
func _can_pause() -> bool:
	if GameState.dead:
		return false
	if DialogueSystem.is_active():
		return false
	for node in get_tree().get_nodes_in_group("modal_ui"):
		if node == self:
			continue
		if node.has_method("is_modal_open") and node.is_modal_open():
			return false
	return true


func open() -> void:
	if _open:
		return
	_open = true
	_status.text = ""
	_refresh_header()
	_root.visible = true
	get_tree().paused = true
	_resume_button.grab_focus()


func resume() -> void:
	if not _open:
		return
	_open = false
	_root.visible = false
	get_tree().paused = false


## 换场景之前必须解除暂停，不然新场景一进去就是冻住的。
func _leave_to(scene: String) -> void:
	_open = false
	_root.visible = false
	get_tree().paused = false
	get_tree().change_scene_to_file(scene)


func _refresh_header() -> void:
	var who := "无"
	var mage := Mage.primary
	if mage != null:
		who = mage.display_name
	var level := get_tree().get_first_node_in_group("level")
	var progress := ""
	if TempleProgress.in_temple:
		progress = "圣殿"
	elif level != null and level.has_method("is_new_forest") and level.is_new_forest():
		progress = "森林探索"
	elif level != null:
		if level.phase == 1:
			progress = "BOSS 战"
		elif level.phase == 2:
			progress = "已通关"
		else:
			var t: float = level.time_left
			progress = "存活 %d:%02d" % [int(t) / 60, int(t) % 60]
	_header.text = "出战：%s\nLv.%d　%s" % [who, GameState.level, progress]

func _do_save() -> void:
	var err := SaveSystem.save_game()
	if err == OK:
		_status.text = "已存档 → %s" % SaveSystem.save_path().get_file()
	else:
		_status.text = "存档失败：%s" % error_string(err)


func _do_load() -> void:
	if SaveSystem.load_game():
		_status.text = "已读取存档"
		_refresh_header()
	else:
		_status.text = "没有可读的存档"


func _build() -> void:
	add_to_group("modal_ui")

	_root = Control.new()
	_root.anchor_right = 1.0
	_root.anchor_bottom = 1.0
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var dim := ColorRect.new()
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	dim.color = Color(0.03, 0.03, 0.05, 0.66)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	var panel := Control.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -PANEL_SIZE.x * 0.5
	panel.offset_top = -PANEL_SIZE.y * 0.5
	panel.offset_right = PANEL_SIZE.x * 0.5
	panel.offset_bottom = PANEL_SIZE.y * 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(panel)

	var frame := PanelContainer.new()
	frame.anchor_right = 1.0
	frame.anchor_bottom = 1.0
	frame.add_theme_stylebox_override("panel", _frame_style())
	panel.add_child(frame)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	frame.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	var title := Label.new()
	title.text = "暂停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color(0.92, 0.90, 1.0))
	title.add_theme_color_override("font_outline_color", Color(0.07, 0.05, 0.12))
	title.add_theme_constant_override("outline_size", 10)
	column.add_child(title)

	_header = Label.new()
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header.add_theme_font_size_override("font_size", 15)
	_header.add_theme_color_override("font_color", Color(0.74, 0.72, 0.84))
	column.add_child(_header)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 6.0)
	column.add_child(gap)

	_resume_button = _add_button(column, "继续游戏", "Esc", Color(0.24, 0.20, 0.36))
	_resume_button.pressed.connect(resume)
	_add_button(column, "保存游戏", "F5", Color(0.20, 0.24, 0.32)) \
			.pressed.connect(_do_save)
	_add_button(column, "读取存档", "F9", Color(0.20, 0.24, 0.32)) \
			.pressed.connect(_do_load)
	_add_button(column, "回维度界面", "", Color(0.22, 0.20, 0.28)) \
			.pressed.connect(func(): _leave_to("res://scenes/ui/dimension_menu.tscn"))
	_add_button(column, "退出游戏", "", Color(0.30, 0.16, 0.20)) \
			.pressed.connect(func(): get_tree().quit())

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 12)
	_status.add_theme_color_override("font_color", Color(0.72, 0.86, 0.72))
	_status.custom_minimum_size = Vector2(0.0, 34.0)
	column.add_child(_status)


## 一行按钮：左边名字，右边快捷键提示。
func _add_button(column: VBoxContainer, text: String, key_hint: String,
		color: Color) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0.0, 44.0)
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_stylebox_override("normal", _button_style(color))
	button.add_theme_stylebox_override("hover", _button_style(color.lightened(0.18)))
	button.add_theme_stylebox_override("pressed", _button_style(color.lightened(0.32)))
	button.add_theme_stylebox_override("focus", _button_style(color.lightened(0.14)))
	var left := Label.new()
	left.text = text
	left.add_theme_font_size_override("font_size", 19)
	left.add_theme_color_override("font_color", Color(1, 1, 1))
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.anchor_left = 0.0
	left.anchor_right = 1.0
	left.offset_left = 16.0
	left.offset_right = -16.0
	left.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	button.add_child(left)
	if key_hint != "":
		var right := Label.new()
		right.text = key_hint
		right.add_theme_font_size_override("font_size", 13)
		right.add_theme_color_override("font_color", Color(0.78, 0.76, 0.88))
		right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		right.mouse_filter = Control.MOUSE_FILTER_IGNORE
		right.anchor_left = 0.0
		right.anchor_right = 1.0
		right.offset_right = -16.0
		button.add_child(right)
	column.add_child(button)
	return button


func _frame_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.09, 0.15, 0.97)
	style.border_color = Color(0.52, 0.48, 0.72, 0.9)
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	return style


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(1, 1, 1, 0.32)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	return style
