extends CanvasLayer
## 魔法书界面：装备栏 + 背包（B）+ 转盘（长按 R）。
##
## 全部用代码搭，因为转盘是环形排布，用场景文件摆反而麻烦。

const ICON_DIR := "res://assets/sprites/ui/books"
const SLOT_SIZE := Vector2(48, 48)
const WHEEL_RADIUS := 150.0

var _root: Control
var _slot_holder: HBoxContainer
var _slot_nodes: Array[Control] = []
var _bag: Panel
var _bag_grid: GridContainer
var _wheel: Control
var _wheel_nodes: Array[Control] = []
var _wheel_open := false
var _wheel_pick := -1


func _ready() -> void:
	layer = 4
	add_to_group("modal_ui")
	_root = Control.new()
	_root.anchor_right = 1.0
	_root.anchor_bottom = 1.0
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_slots()
	_build_bag()
	_build_wheel()
	SpellBook.changed.connect(_refresh)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("book_bag"):
		_bag.visible = not _bag.visible
		if _bag.visible:
			_refresh_bag()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("book_wheel"):
		_open_wheel()
		get_viewport().set_input_as_handled()
	elif event.is_action_released("book_wheel"):
		_close_wheel(true)
		get_viewport().set_input_as_handled()
	elif _wheel_open and event is InputEventMouseButton \
			and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		# 点击转盘上亮着的那本 → 释放
		if _wheel_pick >= 0:
			_close_wheel(true)
		get_viewport().set_input_as_handled()
	elif _bag.visible and event.is_action_pressed("cancel"):
		_bag.visible = false
		get_viewport().set_input_as_handled()


## 背包或转盘开着的时候，别的界面（比如暂停）别来抢 Esc。
func is_modal_open() -> bool:
	return _bag.visible or _wheel_open


func _process(_delta: float) -> void:
	_update_slot_cooldowns()
	if _wheel_open:
		_track_mouse()


# ── 装备栏 ─────────────────────────────────────────────────────────────

func _build_slots() -> void:
	_slot_holder = HBoxContainer.new()
	_slot_holder.add_theme_constant_override("separation", 6)
	_slot_holder.anchor_top = 1.0
	_slot_holder.anchor_bottom = 1.0
	_slot_holder.offset_left = 24.0
	_slot_holder.offset_top = -72.0
	_slot_holder.offset_right = 24.0 + SPellWidth()
	_root.add_child(_slot_holder)
	for i in SpellBook.MAX_EQUIP:
		var box := Panel.new()
		box.custom_minimum_size = SLOT_SIZE
		box.add_theme_stylebox_override("panel", _slot_style(false))
		_slot_holder.add_child(box)
		var icon := TextureRect.new()
		icon.anchor_right = 1.0
		icon.anchor_bottom = 1.0
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)
		var cd := Label.new()
		cd.anchor_right = 1.0
		cd.anchor_bottom = 1.0
		cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cd.add_theme_font_size_override("font_size", 18)
		cd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(cd)
		_slot_nodes.append(box)


func SPellWidth() -> float:
	return (SLOT_SIZE.x + 6.0) * SpellBook.MAX_EQUIP


func _slot_style(active: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.08, 0.12, 0.8)
	s.border_width_left = 2
	s.border_width_top = 2
	s.border_width_right = 2
	s.border_width_bottom = 2
	s.border_color = Color(1.0, 0.85, 0.45) if active else Color(0.5, 0.5, 0.6, 0.6)
	s.corner_radius_top_left = 6
	s.corner_radius_top_right = 6
	s.corner_radius_bottom_right = 6
	s.corner_radius_bottom_left = 6
	return s


func _update_slot_cooldowns() -> void:
	for i in _slot_nodes.size():
		var id: String = SpellBook.equipped[i] if i < SpellBook.equipped.size() else ""
		var label := _slot_nodes[i].get_child(1) as Label
		var cd := float(SpellBook.cooldowns.get(id, 0.0))
		label.text = "%d" % ceili(cd) if cd > 0.5 else ""


# ── 背包 ───────────────────────────────────────────────────────────────

func _build_bag() -> void:
	_bag = Panel.new()
	_bag.visible = false
	_bag.anchor_left = 0.5
	_bag.anchor_top = 0.5
	_bag.anchor_right = 0.5
	_bag.anchor_bottom = 0.5
	_bag.offset_left = -520.0
	_bag.offset_top = -300.0
	_bag.offset_right = 520.0
	_bag.offset_bottom = 300.0
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.06, 0.06, 0.1, 0.96)
	s.border_width_left = 1
	s.border_width_top = 1
	s.border_width_right = 1
	s.border_width_bottom = 1
	s.border_color = Color(0.6, 0.55, 0.9, 0.5)
	s.corner_radius_top_left = 10
	s.corner_radius_top_right = 10
	s.corner_radius_bottom_right = 10
	s.corner_radius_bottom_left = 10
	_bag.add_theme_stylebox_override("panel", s)
	_root.add_child(_bag)

	var title := Label.new()
	title.text = "魔法书背包（点击装备／再点卸下，最多 6 本）　　长按 R 出转盘，点转盘上的书释放"
	title.add_theme_font_size_override("font_size", 20)
	title.position = Vector2(24, 14)
	_bag.add_child(title)

	_bag_grid = GridContainer.new()
	_bag_grid.columns = 9
	_bag_grid.add_theme_constant_override("h_separation", 10)
	_bag_grid.add_theme_constant_override("v_separation", 10)
	_bag_grid.position = Vector2(24, 52)
	_bag.add_child(_bag_grid)


func _refresh_bag() -> void:
	for c in _bag_grid.get_children():
		c.queue_free()
	for id in SpellBook.owned:
		_bag_grid.add_child(_make_entry(id))


func _make_entry(id: String) -> Control:
	var b: Dictionary = SpellBook.books[id]
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(100, 0)
	box.add_theme_constant_override("separation", 2)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(96, 96)
	btn.expand_icon = true
	btn.icon = load("%s/%s.png" % [ICON_DIR, id])
	var equipped := SpellBook.is_equipped(id)
	btn.modulate = Color.WHITE if equipped else Color(1, 1, 1, 0.75)
	btn.pressed.connect(_toggle_equip.bind(id))
	box.add_child(btn)

	var name_label := Label.new()
	name_label.text = "%s  %s" % [b["name"], "★".repeat(SpellBook.star_of(id))]
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 12)
	box.add_child(name_label)

	var up := Button.new()
	up.text = "升级 (%d/%d)" % [SpellBook.star_of(id), SpellBook.MAX_STAR]
	up.add_theme_font_size_override("font_size", 11)
	up.disabled = SpellBook.star_of(id) >= SpellBook.MAX_STAR
	up.pressed.connect(_upgrade.bind(id))
	box.add_child(up)
	return box


func _toggle_equip(id: String) -> void:
	if SpellBook.is_equipped(id):
		SpellBook.equip(SpellBook.equipped.find(id), "")
	elif _free_slot() >= 0:
		SpellBook.equip(_free_slot(), id)
	_refresh_bag()
	_refresh()


func _upgrade(id: String) -> void:
	SpellBook.upgrade(id)
	_refresh_bag()


func _free_slot() -> int:
	for i in SpellBook.equipped.size():
		if SpellBook.equipped[i] == "":
			return i
	return -1


# ── 转盘 ───────────────────────────────────────────────────────────────

func _build_wheel() -> void:
	_wheel = Control.new()
	_wheel.visible = false
	_wheel.anchor_left = 0.5
	_wheel.anchor_top = 0.5
	_wheel.anchor_right = 0.5
	_wheel.anchor_bottom = 0.5
	_wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_wheel)
	for i in SpellBook.MAX_EQUIP:
		var box := Panel.new()
		box.custom_minimum_size = Vector2(56, 56)
		box.size = Vector2(56, 56)
		var a := TAU * float(i) / float(SpellBook.MAX_EQUIP) - PI * 0.5
		box.position = Vector2(cos(a) * WHEEL_RADIUS - 28.0, sin(a) * WHEEL_RADIUS - 28.0)
		box.add_theme_stylebox_override("panel", _slot_style(false))
		_wheel.add_child(box)
		var icon := TextureRect.new()
		icon.anchor_right = 1.0
		icon.anchor_bottom = 1.0
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		box.add_child(icon)
		_wheel_nodes.append(box)


func _open_wheel() -> void:
	_wheel_open = true
	_wheel.visible = true
	_wheel_pick = -1
	for i in _wheel_nodes.size():
		var id: String = SpellBook.equipped[i] if i < SpellBook.equipped.size() else ""
		var icon := _wheel_nodes[i].get_child(0) as TextureRect
		icon.texture = load("%s/%s.png" % [ICON_DIR, id]) if id != "" else null
		_wheel_nodes[i].modulate = Color(1, 1, 1, 0.5)


func _track_mouse() -> void:
	var m := _wheel.get_local_mouse_position()
	var best := -1
	var best_d := WHEEL_RADIUS * 0.9
	for i in _wheel_nodes.size():
		var d := m.distance_to(_wheel_nodes[i].position + Vector2(28, 28))
		if d < best_d:
			best_d = d
			best = i
	if best == _wheel_pick:
		return
	_wheel_pick = best
	for i in _wheel_nodes.size():
		_wheel_nodes[i].modulate = Color(1, 1, 1, 1) if i == best else Color(1, 1, 1, 0.5)


func _close_wheel(apply: bool) -> void:
	_wheel_open = false
	_wheel.visible = false
	if apply and _wheel_pick >= 0:
		var id: String = SpellBook.equipped[_wheel_pick] if _wheel_pick < SpellBook.equipped.size() else ""
		if id != "":
			SpellBook.trigger(id)


func _refresh() -> void:
	for i in _slot_nodes.size():
		var id: String = SpellBook.equipped[i] if i < SpellBook.equipped.size() else ""
		var icon := _slot_nodes[i].get_child(0) as TextureRect
		icon.texture = load("%s/%s.png" % [ICON_DIR, id]) if id != "" else null
		_slot_nodes[i].add_theme_stylebox_override("panel", _slot_style(id != ""))
