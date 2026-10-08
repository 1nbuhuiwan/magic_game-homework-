extends CanvasLayer
## 背包：一个打开的皮箱。
##
##   左半边 —— 魔法书：上面 6 格是出战的（和右下角转盘同一份数据），下面是书库
##   右半边 —— 法器与魔法卷轴：法杖 + 3 个卷轴槽，下面是卷轴库
##
## 卷轴一次性：点一下就是撕开用掉。祝福卷轴多一个「插」按钮，插进法杖之后
## **一直插着**，用法杖放它不消耗；拔下来才回背包。
##
## 界面全部代码搭建，不写场景文件 —— 布局改得频繁，写 .tscn 反而难维护。

const CASE := "res://assets/sprites/ui/case_frame.png"
const BOOK_ICON := "res://assets/sprites/ui/books"
const SCROLL_ICON := "res://assets/sprites/ui/scrolls"
const STAFF_ICON := "res://assets/sprites/ui/staff.png"

const CASE_POS := Vector2(200, 90)
const LEFT := Vector2(320, 224)
const RIGHT := Vector2(876, 224)
const CELL := 92.0
const GAP := 8.0
const SLOT := 62.0
const COLS := 4

## 「编辑祝福卷轴」浮层
const EDITOR_POS := Vector2(410, 150)
const EDITOR_SIZE := Vector2(780, 600)
const ECELL := 108.0
const EGAP := 12.0
const ECOLS := 5

var _root: Control
var _case: TextureRect
var _canvas: Control
var _title_left: Label
var _title_right: Label
## 祝福卷轴挑选浮层（盖在皮箱上面）
var _editor: Control
var _editor_grid: Control
var _editor_count: Label


func _ready() -> void:
	layer = 8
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

	_case = TextureRect.new()
	_case.texture = load(CASE)
	_case.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_case.position = CASE_POS
	_case.size = Vector2(1200, 720)
	_case.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_case.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_case)

	# 网格画在这层上，刷新时整层重来
	_canvas = Control.new()
	_canvas.anchor_right = 1.0
	_canvas.anchor_bottom = 1.0
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_canvas)

	_title_left = _title("魔法书 · 上排是出战的", Vector2(LEFT.x, LEFT.y - 48))
	_title_right = _title("法器 · 魔法卷轴", Vector2(RIGHT.x, RIGHT.y - 48))

	# 祝福卷轴挑选浮层，建好就先藏着
	_editor = _build_editor()
	_root.add_child(_editor)
	_editor.visible = false

	SpellBook.changed.connect(_refresh)
	_root.visible = false
	_refresh()


## 皮箱开着的时候，别的界面别来抢 Esc。
func is_modal_open() -> bool:
	return _root.visible


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("book_bag"):
		toggle()
		get_viewport().set_input_as_handled()
	elif _root.visible and event.is_action_pressed("cancel"):
		# Esc 先关浮层，再关皮箱。
		if _editor.visible:
			_close_editor()
		else:
			close()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	if _root.visible:
		close()
	else:
		open()


func open() -> void:
	_root.visible = true
	_refresh()


func close() -> void:
	_root.visible = false
	if _editor != null:
		_editor.visible = false


# ── 刷新 ───────────────────────────────────────────────────────────────


func _refresh() -> void:
	if _canvas == null:
		return
	for c in _canvas.get_children():
		c.queue_free()

	# ── 左：出战的 6 格 ────────────────────────────────────────────
	for i in SpellBook.MAX_EQUIP:
		var id: String = SpellBook.equipped[i]
		var b := _slot_button(LEFT + Vector2(i * (SLOT + 6.0), 0.0), SLOT,
				_book_tex(id), str(SpellBook.books[id]["name"]) if id != "" else "",
				i == SpellBook.active_slot and id != "")
		if id != "":
			b.pressed.connect(_unequip.bind(i))
		_canvas.add_child(b)

	# ── 左：书库 ──────────────────────────────────────────────────
	var ids := SpellBook.book_ids()
	for i in ids.size():
		var id: String = ids[i]
		var at := LEFT + Vector2((i % COLS) * (CELL + GAP), 82.0 + (i / COLS) * (CELL + GAP))
		var b := _cell(at, _book_tex(id), str(SpellBook.books[id]["name"]),
				SpellBook.is_equipped(id))
		b.pressed.connect(_equip_toggle.bind(id))
		_canvas.add_child(b)

	# ── 右：法杖 + 卷轴槽 ─────────────────────────────────────────
	var staff := _slot_button(RIGHT, 76.0, load(STAFF_ICON),
			str(SpellBook.STAFF["name"]), true)
	staff.tooltip_text = str(SpellBook.STAFF["desc"])
	_canvas.add_child(staff)
	for i in SpellBook.WEAPON_SLOTS:
		var sid := SpellBook.weapon_scrolls[i] if i < SpellBook.weapon_scrolls.size() else ""
		var at := RIGHT + Vector2(92.0 + i * (SLOT + 8.0), 4.0)
		var b := _slot_button(at, SLOT, _scroll_tex(sid),
				str(SpellBook.books[sid]["name"]) if sid != "" else "", sid != "")
		if sid != "":
			b.pressed.connect(_detach.bind(i))
		_canvas.add_child(b)

	# ── 右：编辑祝福卷轴入口 ──────────────────────────────────────
	var edit := _small_button("✎ 编辑祝福卷轴",
			Vector2(RIGHT.x + 250, RIGHT.y - 56), Vector2(230, 34))
	edit.tooltip_text = "挑哪些卷轴算祝福卷轴（祝福卷轴才能插进法杖）"
	edit.pressed.connect(_open_editor)
	_canvas.add_child(edit)

	# ── 右：卷轴库 ────────────────────────────────────────────────
	var sids := SpellBook.scroll_ids()
	for i in sids.size():
		var id: String = sids[i]
		var at := RIGHT + Vector2((i % COLS) * (CELL + GAP), 82.0 + (i / COLS) * (CELL + GAP))
		_canvas.add_child(_scroll_cell(at, id))
	if sids.is_empty():
		_canvas.add_child(_hint("背包里没有卷轴了", RIGHT + Vector2(0, 100)))
	# 卷轴库就在浮层旁边，浮层开着时点点它也要跟着变
	_refresh_editor()


## 卷轴格：点一下撕开用掉；祝福卷轴右下角多一个「插」按钮。
func _scroll_cell(at: Vector2, id: String) -> Control:
	var holder := Control.new()
	holder.position = at
	holder.size = Vector2(CELL, CELL)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var b := _cell(Vector2.ZERO, _scroll_tex(id),
			"%s ×%d" % [SpellBook.books[id]["name"], SpellBook.scroll_count(id)], false)
	b.tooltip_text = "%s　点击 = 撕开使用（一次性）" % SpellBook.books[id]["name"]
	b.pressed.connect(_use.bind(id))
	holder.add_child(b)

	if SpellBook.is_blessed(id):
		holder.add_child(_badge(Vector2.ZERO, "祝"))
		var pin := Button.new()
		pin.text = "插"
		pin.size = Vector2(30, 26)
		pin.position = Vector2(CELL - 32, CELL - 28)
		pin.add_theme_font_size_override("font_size", 13)
		pin.add_theme_stylebox_override("normal", _flat(Color(0.42, 0.32, 0.16)))
		pin.add_theme_stylebox_override("hover", _flat(Color(0.58, 0.44, 0.22)))
		pin.add_theme_stylebox_override("pressed", _flat(Color(0.68, 0.52, 0.26)))
		pin.tooltip_text = "插进法杖（插着不消耗）"
		pin.pressed.connect(_attach.bind(id))
		holder.add_child(pin)
	return holder


func _use(id: String) -> void:
	SpellBook.use_scroll(id)


func _attach(id: String) -> void:
	SpellBook.attach_scroll(id)


func _detach(slot: int) -> void:
	SpellBook.detach_scroll(slot)


func _equip_toggle(id: String) -> void:
	if SpellBook.is_equipped(id):
		for i in SpellBook.MAX_EQUIP:
			if SpellBook.equipped[i] == id:
				SpellBook.equipped[i] = ""
				break
		SpellBook.changed.emit()
		return
	for i in SpellBook.MAX_EQUIP:
		if SpellBook.equipped[i] == "":
			SpellBook.equip(i, id)
			return


func _unequip(i: int) -> void:
	SpellBook.equipped[i] = ""
	SpellBook.changed.emit()


# ── 编辑祝福卷轴 ───────────────────────────────────────────────────────
#
# 以前"哪些卷轴算祝福卷轴"是写死在 spell_book.gd 里的，现在摊开给玩家自己挑。
# 点格子即时回写 SpellBook.set_blessed()，改完存进存档。


func _build_editor() -> Control:
	var wrap := Control.new()
	wrap.anchor_right = 1.0
	wrap.anchor_bottom = 1.0
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 一层更暗的遮罩，挡住后面的皮箱（MOUSE_FILTER_STOP 才会吃掉点击）
	var dim := ColorRect.new()
	dim.anchor_right = 1.0
	dim.anchor_bottom = 1.0
	dim.color = Color(0.02, 0.02, 0.04, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	wrap.add_child(dim)

	var panel := Panel.new()
	panel.position = EDITOR_POS
	panel.size = EDITOR_SIZE
	panel.add_theme_stylebox_override("panel",
			_flat(Color(0.11, 0.09, 0.14, 0.98), Color(0.72, 0.62, 0.42)))
	wrap.add_child(panel)

	var title := Label.new()
	title.text = "编辑祝福卷轴"
	title.position = Vector2(46, 22)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.98, 0.88, 0.68))
	panel.add_child(title)

	var hint := Label.new()
	hint.text = "点一下切换。金色边框 = 算祝福卷轴，能插进法杖（插着不消耗）。"
	hint.position = Vector2(46, 64)
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.72, 0.68, 0.78))
	panel.add_child(hint)

	_editor_count = Label.new()
	_editor_count.position = Vector2(46, 88)
	_editor_count.add_theme_font_size_override("font_size", 14)
	_editor_count.add_theme_color_override("font_color", Color(0.86, 0.80, 0.60))
	panel.add_child(_editor_count)

	_editor_grid = Control.new()
	_editor_grid.position = Vector2(96, 116)
	var erows := ceili(SpellBook.SCROLL_IDS.size() / float(ECOLS))
	_editor_grid.size = Vector2(ECOLS * ECELL + (ECOLS - 1) * EGAP,
			erows * ECELL + (erows - 1) * EGAP)
	_editor_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_editor_grid)

	var reset := _small_button("恢复默认",
			Vector2(96, EDITOR_SIZE.y - 100), Vector2(120, 36))
	reset.tooltip_text = "改回最初那 6 张被动卷轴"
	reset.pressed.connect(_reset_blessed)
	panel.add_child(reset)

	var done := _small_button("完成",
			Vector2(EDITOR_SIZE.x - 96.0 - 120.0, EDITOR_SIZE.y - 100), Vector2(120, 36))
	done.pressed.connect(_close_editor)
	panel.add_child(done)
	return wrap


func _open_editor() -> void:
	_refresh_editor()
	_editor.visible = true


func _close_editor() -> void:
	if _editor != null:
		_editor.visible = false


## 重画那一格格卷轴。即时反映 SpellBook.blessed。
func _refresh_editor() -> void:
	if _editor_grid == null:
		return
	for c in _editor_grid.get_children():
		c.queue_free()
	var ids := SpellBook.all_scroll_ids()
	for i in ids.size():
		var id: String = ids[i]
		var at := Vector2((i % ECOLS) * (ECELL + EGAP), (i / ECOLS) * (ECELL + EGAP))
		var on := SpellBook.is_blessed(id)
		var b := _slot_button(at, ECELL, _scroll_tex(id),
				str(SpellBook.books[id]["name"]), on)
		b.tooltip_text = "%s　%s" % [SpellBook.books[id]["name"],
				"算祝福卷轴（点一下改成普通）" if on else "算普通卷轴（点一下改成祝福）"]
		b.pressed.connect(_bless_toggle.bind(id))
		_editor_grid.add_child(b)
		if on:
			_editor_grid.add_child(_badge(at, "祝"))
	if _editor_count != null:
		_editor_count.text = "当前祝福卷轴：%d / %d" % [
				SpellBook.blessed_ids().size(), ids.size()]


func _bless_toggle(id: String) -> void:
	SpellBook.set_blessed(id, not SpellBook.is_blessed(id))


func _reset_blessed() -> void:
	for id in SpellBook.all_scroll_ids():
		SpellBook.set_blessed(id, SpellBook.DEFAULT_BLESSED.has(id))


# ── 控件小工具 ─────────────────────────────────────────────────────────


func _book_tex(id: String) -> Texture2D:
	return load("%s/%s.png" % [BOOK_ICON, id]) if id != "" else null


func _scroll_tex(id: String) -> Texture2D:
	return load("%s/%s.png" % [SCROLL_ICON, id]) if id != "" else null


func _cell(at: Vector2, tex: Texture2D, label: String, marked: bool) -> Button:
	var b := Button.new()
	b.position = at
	b.size = Vector2(CELL, CELL)
	b.add_theme_stylebox_override("normal", _flat(Color(0.13, 0.10, 0.15, 0.85),
			Color(0.72, 0.62, 0.42) if marked else Color(0.40, 0.34, 0.42)))
	b.add_theme_stylebox_override("hover", _flat(Color(0.20, 0.16, 0.24, 0.95),
			Color(0.90, 0.78, 0.52)))
	b.add_theme_stylebox_override("pressed", _flat(Color(0.26, 0.20, 0.30, 1.0)))
	b.add_theme_stylebox_override("focus", _flat(Color(0.20, 0.16, 0.24, 0.95),
			Color(0.90, 0.78, 0.52)))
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


func _title(text: String, at: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.position = at
	l.size = Vector2(440, 34)
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.98, 0.88, 0.68))
	l.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.06))
	l.add_theme_constant_override("outline_size", 7)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(l)
	return l


func _hint(text: String, at: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.position = at
	l.size = Vector2(460, 20)
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.72, 0.68, 0.78))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## 金色「祝」角标，标在祝福卷轴格子的左上角。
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


## 小号文字按钮，给「编辑祝福卷轴」入口和浮层底部用。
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
