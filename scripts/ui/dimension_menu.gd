extends Control
## 维度选择 —— 游戏的第一个界面。
##
## 先做最朴素的一版：**只有文字和按钮**，没有立绘、没有背景图。
##
## 流程：
##   森林 → 还要选一个初始元素微精灵（main_menu），然后进森林关卡
##   其余 → 直接进游戏（守护神/主角由维度表决定）
##   圣殿 → 最终 BOSS 的地方；通关任意一个维度后解锁，点击先弹已通关主角选择面板，
##          选定才带对应主角/操作/来源进圣殿（取消不改维度/存档）

const COLS := 3
const ENTRY_SIZE := Vector2(300, 112)
const TEMPLE_SCENE := "res://scenes/temple/temple.tscn"

var _temple_panel: Control = null
var _temple_card: Button = null
var _temple_panel_return_focus: Control = null
var _underlay_focus_modes: Array = []
var _entering: bool = false


func _unhandled_input(event: InputEvent) -> void:
	if _temple_panel != null and is_instance_valid(_temple_panel) \
			and event.is_action_pressed("cancel"):
		_close_temple_panel()
		get_viewport().set_input_as_handled()


func _ready() -> void:
	var bgtex := TextureRect.new()
	bgtex.texture = UITheme.tex("backgrounds/night_bg.png")
	bgtex.set_anchors_preset(Control.PRESET_FULL_RECT)
	bgtex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bgtex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bgtex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bgtex)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.02, 0.06, 0.58)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 10)
	center.add_child(col)

	var title := Label.new()
	title.text = "选择维度"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.66))
	title.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.1))
	title.add_theme_constant_override("outline_size", 8)
	col.add_child(title)

	var hint := Label.new()
	hint.text = "每个维度住着一位主角：森林先选初始元素微精灵，其余普通维度直接开始；通关任一维度后解锁圣殿。"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(0.76, 0.74, 0.84))
	col.add_child(hint)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	col.add_child(spacer)

	var grid := GridContainer.new()
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(grid)
	for d in Dimensions.ALL:
		var card := _entry(d)
		grid.add_child(card)
		if str(d["id"]) == Dimensions.TEMPLE_ID:
			_temple_card = card

	# 有存档才给「继续游戏」——直接接回存档，不用重选维度。
	if SaveSystem.has_save():
		var spacer2 := Control.new()
		spacer2.custom_minimum_size = Vector2(0, 8)
		col.add_child(spacer2)
		var cont := Button.new()
		cont.text = "继续游戏（回到上一局的存档点）"
		cont.custom_minimum_size = Vector2(0, 46)
		cont.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cont.add_theme_font_size_override("font_size", 18)
		UITheme.apply_button(cont, "secondary")
		cont.alignment = HORIZONTAL_ALIGNMENT_CENTER
		cont.pressed.connect(_continue)
		col.add_child(cont)


func _entry(d: Dictionary) -> Button:
	var id := str(d["id"])
	var locked := Dimensions.is_locked(id)
	var hero := str(d["hero"])
	var b := Button.new()
	b.custom_minimum_size = ENTRY_SIZE
	b.text = ""
	b.tooltip_text = str(d["desc"])
	b.add_theme_font_size_override("font_size", 16)
	var hue: Variant = d.get("hue", Color(0.6, 0.6, 0.7))
	var tint: Color = hue if hue is Color else Color(0.6, 0.6, 0.7)
	# 卡片底用整块面板（`kit/panel_small`）并按维度色微调，不用 buttons/ 那套拟物图：
	# 那套图下半 24 行是透明的，拉高到 112 会留一条悬空的斜边，字会落在斜边上。
	UITheme.apply_card_button(b, tint)
	var name_label := Label.new()
	name_label.text = str(d["name"])
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	name_label.offset_left = 8.0
	name_label.offset_right = -8.0
	name_label.offset_top = 18.0
	name_label.offset_bottom = -58.0
	name_label.add_theme_font_size_override("font_size", 18)
	name_label.add_theme_color_override("font_color", Color(0.96, 0.95, 1.0))
	name_label.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.08))
	name_label.add_theme_constant_override("outline_size", 4)
	b.add_child(name_label)
	var race_label := Label.new()
	if locked:
		# 圣殿：还没通关任何一关时给一句解锁条件；别的维度照旧"未开放"
		race_label.text = "通关任一维度后开放" if id == Dimensions.TEMPLE_ID else "%s（未开放）" % hero
	else:
		race_label.text = hero
	race_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	race_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	race_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	race_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	race_label.offset_left = 8.0
	race_label.offset_right = -8.0
	race_label.offset_top = 58.0
	race_label.offset_bottom = -18.0
	race_label.add_theme_font_size_override("font_size", 13)
	race_label.add_theme_color_override("font_color", Color(0.86, 0.80, 0.66))
	race_label.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.08))
	race_label.add_theme_constant_override("outline_size", 4)
	b.add_child(race_label)
	# 已经通关这个维度：右上角挂个小徽记（森林打完护法、从圣殿门选"还有些东西没看到"时会出现）
	if TempleProgress.is_cleared(str(d["id"])):
		var done := Label.new()
		done.text = "已通关"
		done.mouse_filter = Control.MOUSE_FILTER_IGNORE
		done.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		done.offset_left = -80.0
		done.offset_right = -8.0
		done.offset_top = 6.0
		done.offset_bottom = 28.0
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		done.add_theme_font_size_override("font_size", 13)
		done.add_theme_color_override("font_color", Color(1.0, 0.88, 0.55))
		done.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.08))
		done.add_theme_constant_override("outline_size", 4)
		b.add_child(done)
	if locked:
		# 圣殿：一关都没通关时进不去（解锁条件见 Dimensions.is_locked）
		b.disabled = true
	else:
		b.pressed.connect(_enter.bind(id))
	return b


func _enter(id: String) -> void:
	if _entering:
		return
	if _temple_panel != null and is_instance_valid(_temple_panel):
		return
	if id == Dimensions.TEMPLE_ID:
		# 圣殿：先确认解锁，再弹主角选择面板；此时不改维度/存档。
		if Dimensions.is_locked(id):
			return
		_open_temple_panel()
		return
	if Dimensions.select(id).is_empty():
		return
	_entering = true
	# 主角专属数值跟着维度走（森林没主角，会整段关掉）
	HeroStats.setup(Dimensions.hero_sprite(id))
	if Dimensions.needs_hero_pick():
		# 森林：只选一个初始元素微精灵，然后直接进新森林关卡。
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
		return
	# 其余维度：不走选人，直接开一局 —— 主角是这一维度定死的，
	# 场景是同一套骨架按维度主题现搭的（见 dimension_level.tscn）。
	var hero := Dimensions.hero_mage(id)
	if hero != null:
		Mage.set_hero(hero)
	else:
		Mage.set_loadout(0)
	GameState.reset_all()
	SaveSystem.delete_save()
	get_tree().change_scene_to_file(Dimensions.level_scene())


func _continue() -> void:
	if _entering:
		return
	if _temple_panel != null and is_instance_valid(_temple_panel):
		return
	_entering = true
	SaveSystem.request_load()
	get_tree().change_scene_to_file(Dimensions.level_scene())


## 打开圣殿主角选择面板：只列出已通关维度的主角，取消不改维度/存档。
func _open_temple_panel() -> void:
	if _temple_panel != null and is_instance_valid(_temple_panel):
		return
	if not TempleProgress.temple_unlocked():
		return
	var ids := TempleProgress.cleared_ids()
	if ids.is_empty():
		return
	var focused := get_viewport().gui_get_focus_owner()
	_temple_panel_return_focus = focused if focused != null and is_ancestor_of(focused) else null
	_disable_underlay_focus()
	var overlay := Control.new()
	overlay.name = "TemplePanel"
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_temple_panel = overlay
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.01, 0.05, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.name = "TemplePanelBox"
	panel.custom_minimum_size = Vector2(1080, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	UITheme.apply_panel(panel, "shop")
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)
	var title := Label.new()
	title.text = "选择进入圣殿的主角"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.66))
	title.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.1))
	title.add_theme_constant_override("outline_size", 6)
	col.add_child(title)
	var progress := Label.new()
	progress.name = "TempleProgressLabel"
	progress.text = "维度进度：%d / %d 已通关　·　圣殿主角伤害加成：+%d%%" % [
		ids.size(), TempleProgress.TEMPLE_IDS.size(),
		roundi(TempleProgress.damage_bonus() * 100.0)]
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress.add_theme_font_size_override("font_size", 18)
	progress.add_theme_color_override("font_color", Color(1.0, 0.84, 0.48))
	col.add_child(progress)
	var hint := Label.new()
	hint.text = "每通关一个不同维度 +%d%% 主角伤害（最多 +%d%%）；所有已获加成全体主角共享，仅在圣殿内生效。" % [
		roundi(TempleProgress.CLEAR_DAMAGE_STEP * 100.0),
		roundi(TempleProgress.CLEAR_DAMAGE_MAX * 100.0)]
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.80, 0.78, 0.88))
	col.add_child(hint)
	var grid := GridContainer.new()
	grid.name = "TempleHeroes"
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(grid)
	var first_card: Button = null
	for id in ids:
		var card := _temple_hero_card(str(id))
		grid.add_child(card)
		if first_card == null:
			first_card = card
	var back := Button.new()
	back.name = "TempleBack"
	back.text = "返回（取消）"
	back.custom_minimum_size = Vector2(220, 42)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.add_theme_font_size_override("font_size", 17)
	UITheme.apply_button(back, "secondary")
	back.pressed.connect(_close_temple_panel)
	col.add_child(back)
	if first_card != null:
		first_card.grab_focus()


func _temple_hero_card(id: String) -> Button:
	var spec := Dimensions.find(id)
	var b := Button.new()
	b.name = "TempleHero_%s" % id
	b.custom_minimum_size = Vector2(330, 164)
	b.tooltip_text = "以%s的主角进入圣殿" % str(spec.get("name", id))
	var hue: Variant = spec.get("hue", Color(0.6, 0.6, 0.7))
	var tint: Color = hue if hue is Color else Color(0.6, 0.6, 0.7)
	UITheme.apply_card_button(b, tint)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	b.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(box)
	var name_label := Label.new()
	name_label.text = "%s · %s" % [str(spec.get("name", id)), Dimensions.hero_display_name(id)]
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.add_theme_font_size_override("font_size", 21)
	name_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
	name_label.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.08))
	name_label.add_theme_constant_override("outline_size", 4)
	box.add_child(name_label)
	var progress_label := Label.new()
	progress_label.text = "进度：已通关　·　通关伤害加成 +%d%%" % roundi(TempleProgress.CLEAR_DAMAGE_STEP * 100.0)
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_label.add_theme_font_size_override("font_size", 13)
	progress_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.60))
	box.add_child(progress_label)
	var ability_label := Label.new()
	var ability_name := str((TempleProgress.ABILITIES.get(id, {}) as Dictionary).get("name", "维度能力"))
	ability_label.text = "能力：%s（%s）" % [ability_name, TempleProgress.ability_text(id)]
	ability_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ability_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ability_label.add_theme_font_size_override("font_size", 13)
	ability_label.add_theme_color_override("font_color", Color(0.86, 0.82, 0.74))
	box.add_child(ability_label)
	b.pressed.connect(_choose_temple_hero.bind(id))
	return b


## 面板里选定主角后才切场景：初始化主角、操作与来源，清掉当前单局存档。
func _choose_temple_hero(id: String) -> void:
	if _entering:
		return
	if not id in TempleProgress.TEMPLE_IDS or not TempleProgress.is_cleared(id):
		return
	if Dimensions.select(Dimensions.TEMPLE_ID).is_empty():
		return
	_entering = true
	_close_temple_panel()
	TempleProgress.source_dimension = id
	TempleProgress.in_temple = true
	var sprite := Dimensions.hero_sprite(id)
	HeroStats.setup(sprite)
	if sprite != "":
		Mage.set_hero(Dimensions.hero_mage(id))
	else:
		# 森林：Sylwen + 默认初始微精灵，直接进圣殿（不走森林关卡/选人界面）。
		Mage.set_loadout(0)
	GameState.reset_all()
	SaveSystem.delete_save()
	get_tree().change_scene_to_file(TEMPLE_SCENE)


func _close_temple_panel() -> void:
	if _temple_panel != null and is_instance_valid(_temple_panel):
		_temple_panel.visible = false
		_temple_panel.queue_free()
	_temple_panel = null
	_restore_underlay_focus()
	var restore := _temple_panel_return_focus
	_temple_panel_return_focus = null
	if _entering:
		return
	if restore == null or not is_instance_valid(restore) or not restore.is_inside_tree() \
			or restore.is_queued_for_deletion():
		restore = _temple_card
	if restore != null and is_instance_valid(restore) and restore.is_inside_tree() \
			and not restore.is_queued_for_deletion():
		restore.grab_focus()


func _disable_underlay_focus() -> void:
	_underlay_focus_modes.clear()
	for node in find_children("*", "Button", true, false):
		var b := node as Button
		if b == null:
			continue
		_underlay_focus_modes.append([b, b.focus_mode])
		b.focus_mode = Control.FOCUS_NONE


func _restore_underlay_focus() -> void:
	for entry in _underlay_focus_modes:
		var b := entry[0] as Button
		if b != null and is_instance_valid(b) and not b.is_queued_for_deletion():
			b.focus_mode = entry[1]
	_underlay_focus_modes.clear()


func _flat(bg: Color, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(8)
	return s
