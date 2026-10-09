extends CanvasLayer
## 魔法铺：落叶镇里把「卷轴」变成「祝福卷轴」的地方。
##
## 卷轴的"是不是祝福"以前写死在代码里，现在归这里管 —— 点一下切换。
## 祝福卷轴才有资格附到法器上（见背包里点武器打开的「武器附魔」）。
##
## 界面全部代码搭建，和皮箱背包一个路数。

const SCROLL_ICON := "res://assets/sprites/ui/scrolls"

const PANEL_POS := Vector2(350, 140)
const PANEL_SIZE := Vector2(900, 620)
const CELL := 118.0
const GAP := 14.0
const COLS := 5
const GRID_X := 127.0
const GRID_Y := 130.0

var _root: Control
var _grid: Control
var _count: Label


func _ready() -> void:
	layer = 8
	add_to_group("modal_ui")
	add_to_group("magic_shop")
	_build()
	SpellBook.changed.connect(_refresh)
	_root.visible = false
	_refresh()


func is_modal_open() -> bool:
	return _root.visible


func open() -> void:
	_root.visible = true
	_refresh()


func close() -> void:
	_root.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _root.visible and event.is_action_pressed("cancel"):
		close()
		get_viewport().set_input_as_handled()


# ── 搭建 ───────────────────────────────────────────────────────────────


func _build() -> void:
	_root = Control.new()
	_root.anchor_right = 1.0
	_root.anchor_bottom = 1.0
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var dim := ColorRect.new()
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	dim.color = Color(0.03, 0.03, 0.05, 0.7)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	var panel := Panel.new()
	panel.position = PANEL_POS
	panel.size = PANEL_SIZE
	panel.add_theme_stylebox_override("panel",
			_flat(Color(0.13, 0.10, 0.16, 0.98), Color(0.78, 0.62, 0.36)))
	_root.add_child(panel)

	var title := Label.new()
	title.text = "魔法铺"
	title.position = Vector2(46, 22)
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.62))
	panel.add_child(title)

	var hint := Label.new()
	hint.text = "「卷轴我替你祝个福。」点一下卷轴：金色边框 = 祝福卷轴，能附到法器上。"
	hint.position = Vector2(46, 70)
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(0.76, 0.72, 0.84))
	panel.add_child(hint)

	_count = Label.new()
	_count.position = Vector2(46, 96)
	_count.add_theme_font_size_override("font_size", 15)
	_count.add_theme_color_override("font_color", Color(0.90, 0.82, 0.58))
	panel.add_child(_count)

	_grid = Control.new()
	_grid.position = Vector2(GRID_X, GRID_Y)
	var rows := ceili(SpellBook.SCROLL_IDS.size() / float(COLS))
	_grid.size = Vector2(COLS * CELL + (COLS - 1) * GAP,
			rows * CELL + (rows - 1) * GAP)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_grid)

	var reset := _small_button("恢复默认",
			Vector2(GRID_X, PANEL_SIZE.y - 92.0), Vector2(120, 36))
	reset.tooltip_text = "改回最初那 6 张被动卷轴"
	reset.pressed.connect(_reset_blessed)
	panel.add_child(reset)

	var leave := _small_button("离开",
			Vector2(PANEL_SIZE.x - GRID_X - 120.0, PANEL_SIZE.y - 92.0),
			Vector2(120, 36))
	leave.pressed.connect(close)
	panel.add_child(leave)


func _refresh() -> void:
	if _grid == null:
		return
	for c in _grid.get_children():
		c.queue_free()
	var ids := SpellBook.all_scroll_ids()
	for i in ids.size():
		var id: String = ids[i]
		var at := Vector2((i % COLS) * (CELL + GAP), (i / COLS) * (CELL + GAP))
		var on := SpellBook.is_blessed(id)
		var b := _slot_button(at, CELL, _scroll_tex(id), _name(id), on)
		b.tooltip_text = "%s　%s" % [_name(id),
				"祝福卷轴（点一下改回普通）" if on else "普通卷轴（点一下祝个福）"]
		b.pressed.connect(_toggle.bind(id))
		_grid.add_child(b)
		if on:
			_grid.add_child(_badge(at, "祝"))
	_count.text = "当前祝福卷轴：%d / %d" % [SpellBook.blessed_ids().size(), ids.size()]


func _toggle(id: String) -> void:
	SpellBook.set_blessed(id, not SpellBook.is_blessed(id))


func _reset_blessed() -> void:
	for id in SpellBook.all_scroll_ids():
		SpellBook.set_blessed(id, SpellBook.DEFAULT_BLESSED.has(id))


# ── 控件小工具 ─────────────────────────────────────────────────────────


func _name(id: String) -> String:
	return str(SpellBook.books[id]["name"]) if SpellBook.books.has(id) else id


func _scroll_tex(id: String) -> Texture2D:
	return load("%s/%s.png" % [SCROLL_ICON, id]) if id != "" else null


func _badge(at: Vector2, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.position = at + Vector2(6, 3)
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.04))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _cell(at: Vector2, tex: Texture2D, label: String, marked: bool) -> Button:
	var b := Button.new()
	b.position = at
	b.size = Vector2(CELL, CELL)
	b.add_theme_stylebox_override("normal", _flat(Color(0.13, 0.10, 0.15, 0.85),
			Color(0.78, 0.66, 0.40) if marked else Color(0.40, 0.34, 0.42)))
	b.add_theme_stylebox_override("hover", _flat(Color(0.20, 0.16, 0.24, 0.95),
			Color(0.92, 0.80, 0.54)))
	b.add_theme_stylebox_override("pressed", _flat(Color(0.26, 0.20, 0.30, 1.0)))
	b.add_theme_stylebox_override("focus", _flat(Color(0.20, 0.16, 0.24, 0.95),
			Color(0.92, 0.80, 0.54)))
	var icon := TextureRect.new()
	icon.texture = tex
	# **顺序要紧**：先关掉「按贴图算最小尺寸」，再设 size，
	# 否则会被 64x64 的贴图顶住，怎么设都缩不小。
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(8, 4)
	icon.size = Vector2(CELL - 16, CELL - 26)
	b.add_child(icon)
	var cap := Label.new()
	cap.text = label
	cap.anchor_right = 1.0
	cap.offset_top = CELL - 22.0
	cap.offset_bottom = CELL - 4.0
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.clip_text = true
	cap.add_theme_font_size_override("font_size", 12)
	cap.add_theme_color_override("font_color", Color(0.94, 0.92, 1.0))
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(cap)
	return b


func _slot_button(at: Vector2, size_px: float, tex: Texture2D, label: String,
		marked: bool) -> Button:
	var b := _cell(at, tex, label, marked)
	b.size = Vector2(size_px, size_px)
	var cap: Label = b.get_child(1)
	cap.offset_top = size_px - 20.0
	cap.offset_bottom = size_px - 3.0
	var icon: TextureRect = b.get_child(0)
	icon.position = Vector2(6, 3)
	icon.size = Vector2(size_px - 12, size_px - 24)
	return b


func _small_button(text: String, at: Vector2, size_px: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.position = at
	b.size = size_px
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_stylebox_override("normal", _flat(Color(0.30, 0.24, 0.16)))
	b.add_theme_stylebox_override("hover", _flat(Color(0.44, 0.35, 0.20),
			Color(0.90, 0.78, 0.52)))
	b.add_theme_stylebox_override("pressed", _flat(Color(0.54, 0.42, 0.24)))
	return b


func _flat(bg: Color, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	return s
