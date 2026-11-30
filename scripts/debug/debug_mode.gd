extends Node
## 调试模式。
##
## 启用：
##   1. 在任意界面依次按 1 1 4 5 1 4（启动代码 114514）；
##   2. 或启动时带参数 --debug-code=114514（或 -- --debug-code=114514）。
## 启用后：
##   F1 打开 / 关闭场景切换面板；
##   F2 重载当前场景；
##   [ / ] 上一个 / 下一个场景；
##   Esc 关闭面板。
##
## 面板打开时暂停游戏；关闭时恢复打开前的暂停状态。

const CODE := "114514"
const LAYER := 120

const SCENES := [
	{"id": "dimension_menu", "name": "维度选择", "path": "res://scenes/ui/dimension_menu.tscn", "kind": "menu"},
	{"id": "forest", "name": "森林 · 新版", "path": "res://scenes/forest/forest_level.tscn", "kind": "forest"},
	{"id": "arena", "name": "旧竞技场（教学）", "path": "res://scenes/main.tscn", "kind": "forest"},
	{"id": "desert", "name": "沙漠 · 骷髅人", "path": "res://scenes/world/dimension_level.tscn", "kind": "dimension", "dimension": "desert"},
	{"id": "ocean", "name": "海洋 · 鲨鱼娘", "path": "res://scenes/world/dimension_level.tscn", "kind": "dimension", "dimension": "ocean"},
	{"id": "swamp", "name": "污地 · 泥人", "path": "res://scenes/world/dimension_level.tscn", "kind": "dimension", "dimension": "swamp"},
	{"id": "volcano", "name": "火山 · 火焰人", "path": "res://scenes/world/dimension_level.tscn", "kind": "dimension", "dimension": "volcano"},
	{"id": "glacier", "name": "冰川 · 冰人", "path": "res://scenes/world/dimension_level.tscn", "kind": "dimension", "dimension": "glacier"},
	{"id": "primary", "name": "选择初始微精灵", "path": "res://scenes/ui/main_menu.tscn", "kind": "primary"},
	{"id": "town", "name": "落叶镇", "path": "res://scenes/town/town.tscn", "kind": "town"},
	{"id": "room", "name": "主角房间", "path": "res://scenes/town/room.tscn", "kind": "town"},
	{"id": "demo3d", "name": "3D Demo（备选）", "path": "res://scenes/demo/lowpoly_demo.tscn", "kind": "demo"},
	{"id": "sylwen3d", "name": "Sylwen 3D（新）", "path": "res://assets/sprites/actors/sylwen/godot/sylwen_demo.tscn", "kind": "demo"},
	{"id": "sylwen2d", "name": "Sylwen 2D（新）", "path": "res://scenes/demo/sylwen_2d_view.tscn", "kind": "demo"},
]

var enabled := false

var _buffer := ""
var _panel: PanelContainer
var _badge: Label
var _toast: Label
var _info: Label
var _buttons := {}
var _panel_open := false
var _was_paused := false
var _toast_tween: Tween
var _cli_done := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_check_cli()


func _check_cli() -> void:
	for a in OS.get_cmdline_user_args():
		if a == CODE or a == "--debug-code=" + CODE:
			_enable_from_cli()
			return
	for a in OS.get_cmdline_args():
		if a == "--debug-code=" + CODE:
			_enable_from_cli()
			return


func _enable_from_cli() -> void:
	if _cli_done:
		return
	_cli_done = true
	set_enabled(true)
	call_deferred("open_panel")


# ---------------------------------------------------------------- 对外

## 检查启动代码。测试和 UI 都可以调用；正确时只启用，不自动开面板。
func try_code(input: String) -> bool:
	if input != CODE:
		return false
	set_enabled(true)
	return true


func set_enabled(value: bool) -> void:
	enabled = value
	_buffer = ""
	if _badge != null:
		_badge.visible = value
	if not value:
		close_panel()


## 打开场景切换面板（暂停游戏）。
func open_panel() -> void:
	if not enabled or _panel == null or _panel_open:
		return
	_was_paused = get_tree().paused
	get_tree().paused = true
	_panel.visible = true
	_panel_open = true
	_refresh()


## 关闭面板，恢复打开前的暂停状态。
func close_panel() -> void:
	if _panel == null or not _panel_open:
		return
	_panel.visible = false
	_panel_open = false
	get_tree().paused = _was_paused
	_was_paused = false


func show_toast(text: String) -> void:
	if _toast == null:
		return
	_toast.text = text
	_toast.visible = true
	_toast.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.4)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)
	_toast_tween.finished.connect(func() -> void:
		_toast.visible = false
	)


# ---------------------------------------------------------------- 输入

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return

	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return

	if not enabled:
		var d := _digit(key.keycode)
		if d >= 0:
			_buffer += str(d)
			if _buffer.length() > CODE.length():
				_buffer = _buffer.substr(_buffer.length() - CODE.length())
			if _buffer == CODE:
				_buffer = ""
				try_code(CODE)
				show_toast("DEBUG MODE ON")
				open_panel()
				get_viewport().set_input_as_handled()
		else:
			_buffer = ""
		return

	if key.keycode == KEY_F1:
		if _panel_open:
			close_panel()
		else:
			open_panel()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_F2:
		_reload_current()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_ESCAPE and _panel_open:
		close_panel()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_BRACKETLEFT:
		_cycle(-1)
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_BRACKETRIGHT:
		_cycle(1)
		get_viewport().set_input_as_handled()


func _digit(k: int) -> int:
	if k >= KEY_0 and k <= KEY_9:
		return k - KEY_0
	if k >= KEY_KP_0 and k <= KEY_KP_9:
		return k - KEY_KP_0
	return -1


# ---------------------------------------------------------------- 切场景

func _switch_to(entry: Dictionary) -> void:
	if not enabled:
		return
	close_panel()
	get_tree().paused = false
	_prepare(entry)
	SceneRouter.go_to(str(entry["path"]), 0.12)


func _prepare(entry: Dictionary) -> void:
	var kind := str(entry.get("kind", ""))
	match kind:
		"forest":
			Dimensions.select("forest")
			HeroStats.setup("")
			Mage.set_loadout(0)
			GameState.reset_all()
		"dimension":
			var id := str(entry.get("dimension", ""))
			if id != "":
				Dimensions.select(id)
			var md := Dimensions.hero_mage(id)
			if md != null:
				Mage.set_hero(md)
			GameState.reset_all()
		"primary", "town":
			Dimensions.select("forest")
			HeroStats.setup("")
			Mage.set_loadout(0)
			GameState.reset_all()
		_:
			pass


func _reload_current() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var path := scene.scene_file_path
	if path == "":
		return
	close_panel()
	get_tree().paused = false
	SceneRouter.go_to(path, 0.1)


func _cycle(dir: int) -> void:
	var scene := get_tree().current_scene
	var cur_path := scene.scene_file_path if scene != null else ""
	var idx := -1
	for i in SCENES.size():
		if _is_current(SCENES[i], cur_path):
			idx = i
			break
	if idx == -1:
		idx = 0
	else:
		idx = posmod(idx + dir, SCENES.size())
	_switch_to(SCENES[idx])


func _is_current(entry: Dictionary, cur_path: String) -> bool:
	if str(entry["path"]) != cur_path:
		return false
	if str(entry.get("kind", "")) == "dimension":
		return str(entry.get("dimension", "")) == Dimensions.current_id
	return true


func _refresh() -> void:
	var scene := get_tree().current_scene
	var cur_path := scene.scene_file_path if scene != null else ""
	for e in SCENES:
		var b: Button = _buttons.get(e["id"])
		if b == null:
			continue
		var cur := _is_current(e, cur_path)
		b.text = ("▶ " if cur else "   ") + str(e["name"])
		b.modulate = Color(1, 1, 1) if cur else Color(0.82, 0.88, 0.98)
	if _info != null:
		var file := cur_path.get_file() if cur_path != "" else "?"
		_info.text = "当前：%s    Lv.%d    FPS %d    paused=%s" % [
			file, GameState.level, Engine.get_frames_per_second(), str(get_tree().paused)
		]


# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = LAYER
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)

	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_panel = PanelContainer.new()
	_panel.position = Vector2(48.0, 48.0)
	_panel.size = Vector2(600.0, 700.0)
	_panel.visible = false
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.11, 0.97)
	sb.border_color = Color(0.35, 0.55, 0.75, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	_panel.add_theme_stylebox_override("panel", sb)
	root.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "DEBUG · 场景切换"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "启动代码 114514 · F1 关闭 · F2 重载 · [ / ] 切换"
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.65, 0.78, 0.90))
	vbox.add_child(sub)

	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 13)
	_info.add_theme_color_override("font_color", Color(0.72, 0.82, 0.92))
	vbox.add_child(_info)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(grid)

	for e in SCENES:
		var b := Button.new()
		b.text = "   " + str(e["name"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(270.0, 40.0)
		b.process_mode = Node.PROCESS_MODE_ALWAYS
		b.pressed.connect(_switch_to.bind(e))
		grid.add_child(b)
		_buttons[e["id"]] = b

	var close := Button.new()
	close.text = "关闭面板（F1）"
	close.custom_minimum_size = Vector2(0.0, 36.0)
	close.process_mode = Node.PROCESS_MODE_ALWAYS
	close.pressed.connect(close_panel)
	vbox.add_child(close)

	var reload := Button.new()
	reload.text = "重载当前场景（F2）"
	reload.custom_minimum_size = Vector2(0.0, 36.0)
	reload.process_mode = Node.PROCESS_MODE_ALWAYS
	reload.pressed.connect(_reload_current)
	vbox.add_child(reload)

	var exit := Button.new()
	exit.text = "退出调试模式"
	exit.custom_minimum_size = Vector2(0.0, 30.0)
	exit.process_mode = Node.PROCESS_MODE_ALWAYS
	exit.pressed.connect(func() -> void: set_enabled(false))
	vbox.add_child(exit)

	_badge = Label.new()
	_badge.text = "DEBUG · F1"
	_badge.position = Vector2(1450.0, 858.0)
	_badge.add_theme_font_size_override("font_size", 14)
	_badge.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35))
	_badge.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_badge.add_theme_constant_override("shadow_offset_x", 2)
	_badge.add_theme_constant_override("shadow_offset_y", 2)
	_badge.visible = false
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_badge)

	_toast = Label.new()
	_toast.position = Vector2(610.0, 92.0)
	_toast.add_theme_font_size_override("font_size", 22)
	_toast.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))
	_toast.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_toast.add_theme_constant_override("shadow_offset_x", 2)
	_toast.add_theme_constant_override("shadow_offset_y", 2)
	_toast.visible = false
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast)


func _process(_delta: float) -> void:
	if _panel != null and _panel.visible:
		_refresh()
