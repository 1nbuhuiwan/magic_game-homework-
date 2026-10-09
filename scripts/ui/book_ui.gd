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

## 「武器附魔」二级菜单（点法杖打开）
const ENCHANT_POS := Vector2(430, 90)
const ENCHANT_SIZE := Vector2(740, 760)
const ECELL := 108.0
const EGAP := 12.0
const ECOLS := 5
const E_SLOT := 108.0
const E_SLOT_GAP := 16.0

var _root: Control
var _case: TextureRect
var _canvas: Control
var _title_left: Label
var _title_right: Label
## 武器附魔二级菜单（盖在皮箱上面）
var _enchant: Control
var _enchant_slots: Control
var _enchant_list: Control
var _enchant_panel: Panel
var _enchant_done: Button
## 出战栏下方那行小提示（装不下卷轴时用）
var _note: Label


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

	_title_left = _title("出战栏 · 书按 E / 卷轴按 K", Vector2(LEFT.x, LEFT.y - 48))
	_title_right = _title("法器 · 魔法卷轴", Vector2(RIGHT.x, RIGHT.y - 48))

	# 武器附魔二级菜单，建好就先藏着
	_enchant = _build_enchant()
	_root.add_child(_enchant)
	_enchant.visible = false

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
		# Esc 先关二级菜单，再关皮箱。
		if _enchant.visible:
			_close_enchant()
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
	if _enchant != null:
		_enchant.visible = false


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
				_icon_tex(id), str(SpellBook.books[id]["name"]) if id != "" else "",
				i == SpellBook.active_slot and id != "")
		if id != "":
			if SpellBook.is_scroll(id):
				b.tooltip_text = "%s　普通卷轴：轮到这一格时按 K 放（一次性）" \
						% SpellBook.books[id]["name"]
			else:
				b.tooltip_text = "%s　魔法书：轮到这一格时按 E 放" \
						% SpellBook.books[id]["name"]
			b.pressed.connect(_unequip.bind(i))
		_canvas.add_child(b)
	# 装备栏放不下的提示（平时空着）
	_note = _hint("", Vector2(LEFT.x, LEFT.y - 26))
	_canvas.add_child(_note)

	# ── 左：书库 ──────────────────────────────────────────────────
	var ids := SpellBook.book_ids()
	for i in ids.size():
		var id: String = ids[i]
		var at := LEFT + Vector2((i % COLS) * (CELL + GAP), 82.0 + (i / COLS) * (CELL + GAP))
		var b := _cell(at, _book_tex(id), str(SpellBook.books[id]["name"]),
				SpellBook.is_equipped(id))
		b.pressed.connect(_equip_toggle.bind(id))
		_canvas.add_child(b)

	# ── 右：法杖（**点它**开「武器附魔」二级菜单）+ 已附魔一览 ──────
	var staff := _slot_button(RIGHT, 76.0, load(STAFF_ICON),
			str(SpellBook.STAFF["name"]), true)
	staff.tooltip_text = "%s\n点击打开武器附魔。" % str(SpellBook.STAFF["desc"])
	staff.pressed.connect(_open_enchant)
	_canvas.add_child(staff)
	var shown := 0
	for i in SpellBook.WEAPON_SLOTS:
		var sid := SpellBook.weapon_scrolls[i] if i < SpellBook.weapon_scrolls.size() else ""
		var at := RIGHT + Vector2(92.0 + i * (SLOT + 8.0), 4.0)
		var b := _slot_button(at, SLOT, _scroll_tex(sid),
				str(SpellBook.books[sid]["name"]) if sid != "" else "", false)
		# 只读：要插要拔都去二级菜单，免得在背包里误触
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if sid != "":
			shown += 1
		_canvas.add_child(b)
	_canvas.add_child(_hint("点法杖 → 武器附魔（已附 %d/%d）"
			% [shown, SpellBook.WEAPON_SLOTS], Vector2(RIGHT.x + 250, RIGHT.y - 24)))

	# ── 右：卷轴库 ────────────────────────────────────────────────
	var sids := SpellBook.scroll_ids()
	for i in sids.size():
		var id: String = sids[i]
		var at := RIGHT + Vector2((i % COLS) * (CELL + GAP), 82.0 + (i / COLS) * (CELL + GAP))
		_canvas.add_child(_scroll_cell(at, id))
	if sids.is_empty():
		_canvas.add_child(_hint("背包里没有卷轴了", RIGHT + Vector2(0, 100)))
	# 二级菜单开着的时候，背后的皮箱也得跟着变
	_refresh_enchant()


## 卷轴格。
##   普通卷轴：点一下**装进装备栏**（不会当场用掉），之后按 K 放。
##   祝福卷轴：点一下开武器附魔 —— 它绑在法器上，跟着普通攻击一起放。
func _scroll_cell(at: Vector2, id: String) -> Control:
	var holder := Control.new()
	holder.position = at
	holder.size = Vector2(CELL, CELL)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var blessed := SpellBook.is_blessed(id)
	var equipped := SpellBook.is_equipped(id)
	var b := _cell(Vector2.ZERO, _scroll_tex(id),
			"%s ×%d" % [SpellBook.books[id]["name"], SpellBook.scroll_count(id)], equipped)
	if blessed:
		b.tooltip_text = "%s　祝福卷轴：绑在法器上，跟着普通攻击一起放。\n点击打开武器附魔。" \
				% SpellBook.books[id]["name"]
		b.pressed.connect(_open_enchant)
	else:
		b.tooltip_text = "%s　点击 = 装进装备栏（一次性，装好后轮到这格按 K 放）" \
				% SpellBook.books[id]["name"]
		b.pressed.connect(_equip_scroll.bind(id))
	holder.add_child(b)

	if blessed:
		holder.add_child(_badge(Vector2.ZERO, "祝"))
	elif equipped:
		holder.add_child(_badge(Vector2.ZERO, "装"))
	return holder


## 把普通卷轴装进装备栏。装不下就提示一声，别让它看起来"点了没反应"。
func _equip_scroll(id: String) -> void:
	if SpellBook.equip_scroll(id):
		return
	if _note != null:
		_note.text = "装备栏满了 —— 先点格子里的东西把它拿出来。"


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


# ── 武器附魔（点法杖打开的二级菜单）───────────────────────────────────
#
# 祝福卷轴附到法器上：被动型插着就生效，主动型跟着普通攻击一起放，都不消耗。
# 背包那一屏只看得到"附了什么"，要插要拔都进这一层改。
#
# 注意"哪些卷轴算祝福"不归这里管 —— 那是落叶镇魔法铺的事。


func _build_enchant() -> Control:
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
	panel.position = ENCHANT_POS
	panel.size = ENCHANT_SIZE
	panel.add_theme_stylebox_override("panel",
			_flat(Color(0.11, 0.09, 0.14, 0.98), Color(0.72, 0.62, 0.42)))
	wrap.add_child(panel)
	_enchant_panel = panel

	panel.add_child(_inner("武器附魔 · %s" % str(SpellBook.STAFF["name"]),
			Vector2(46, 20), 26, Color(0.98, 0.88, 0.68)))
	panel.add_child(_inner("祝福卷轴附在法器上：被动型插着就生效，主动型跟着普通攻击一起放，都不消耗。",
			Vector2(46, 60), 15, Color(0.72, 0.68, 0.78)))
	panel.add_child(_inner("杖上的槽位（点一下拔下来）",
			Vector2(46, 96), 16, Color(0.90, 0.84, 0.62)))

	_enchant_slots = Control.new()
	var slot_w := SpellBook.WEAPON_SLOTS * E_SLOT \
			+ (SpellBook.WEAPON_SLOTS - 1) * E_SLOT_GAP
	_enchant_slots.position = Vector2((ENCHANT_SIZE.x - slot_w) * 0.5, 126.0)
	_enchant_slots.size = Vector2(slot_w, E_SLOT)
	_enchant_slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_enchant_slots)

	panel.add_child(_inner("背包里的祝福卷轴（点一下附到杖上）",
			Vector2(46, 256), 16, Color(0.90, 0.84, 0.62)))

	_enchant_list = Control.new()
	_enchant_list.position = Vector2(76, 288)
	_enchant_list.size = Vector2(ECOLS * ECELL + (ECOLS - 1) * EGAP, 400)
	_enchant_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_enchant_list)

	var done := _small_button("完成",
			Vector2(ENCHANT_SIZE.x - 76.0 - 120.0, ENCHANT_SIZE.y - 92.0),
			Vector2(120, 36))
	done.pressed.connect(_close_enchant)
	panel.add_child(done)
	_enchant_done = done
	return wrap


func _open_enchant() -> void:
	_refresh_enchant()
	_enchant.visible = true


func _close_enchant() -> void:
	if _enchant != null:
		_enchant.visible = false


## 重画槽位和可附魔的卷轴。即时反映 SpellBook.weapon_scrolls / blessed。
func _refresh_enchant() -> void:
	if _enchant_slots == null:
		return
	for c in _enchant_slots.get_children() + _enchant_list.get_children():
		c.queue_free()
	for i in SpellBook.WEAPON_SLOTS:
		var sid := SpellBook.weapon_scrolls[i] if i < SpellBook.weapon_scrolls.size() else ""
		var at := Vector2(i * (E_SLOT + E_SLOT_GAP), 0.0)
		var b := _slot_button(at, E_SLOT, _scroll_tex(sid),
				str(SpellBook.books[sid]["name"]) if sid != "" else "空槽", sid != "")
		if sid != "":
			b.tooltip_text = "%s　点击拔下，回到背包" % SpellBook.books[sid]["name"]
			b.pressed.connect(_detach.bind(i))
		else:
			b.tooltip_text = "空槽位。点下面的祝福卷轴附上来。"
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_enchant_slots.add_child(b)

	# 能附魔的 = 背包里有货的祝福卷轴
	var avail: Array[String] = []
	for id in SpellBook.scroll_ids():
		if SpellBook.is_blessed(id):
			avail.append(id)
	# 面板高度跟着条目数走，不然卷轴少的时候下半截空一大块。
	var rows := maxi(1, ceili(avail.size() / float(ECOLS)))
	var height := 288.0 + rows * ECELL + (rows - 1) * EGAP + 110.0
	_enchant_panel.size = Vector2(ENCHANT_SIZE.x, height)
	_enchant_panel.position = Vector2(ENCHANT_POS.x, (ENCHANT_POS.y * 2.0 + ENCHANT_SIZE.y - height) * 0.5)
	_enchant_done.position = Vector2(ENCHANT_SIZE.x - 76.0 - 120.0, height - 92.0)
	if avail.is_empty():
		_enchant_list.add_child(_hint("背包里没有祝福卷轴。去落叶镇的魔法铺把卷轴祝个福。",
				Vector2.ZERO))
		return
	for i in avail.size():
		var id: String = avail[i]
		var at := Vector2((i % ECOLS) * (ECELL + EGAP), (i / ECOLS) * (ECELL + EGAP))
		var b := _slot_button(at, ECELL, _scroll_tex(id),
				"%s ×%d" % [SpellBook.books[id]["name"], SpellBook.scroll_count(id)], true)
		b.tooltip_text = "%s　点击附到法杖上（从背包移到杖上）" % SpellBook.books[id]["name"]
		b.pressed.connect(_attach.bind(id))
		_enchant_list.add_child(b)
		_enchant_list.add_child(_badge(at, "祝"))


## 二级菜单里用的标签（挂在面板下面，所以不走 _root）。
func _inner(text: String, at: Vector2, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = at
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# ── 控件小工具 ─────────────────────────────────────────────────────────


func _book_tex(id: String) -> Texture2D:
	return load("%s/%s.png" % [BOOK_ICON, id]) if id != "" else null


## 装备栏那一排书和卷轴混着放，图标得按类型挑目录。
func _icon_tex(id: String) -> Texture2D:
	if id == "":
		return null
	return _scroll_tex(id) if SpellBook.is_scroll(id) else _book_tex(id)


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
