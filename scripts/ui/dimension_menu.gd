extends Control
## 维度选择 —— 游戏的第一个界面。
##
## 先做最朴素的一版：**只有文字和按钮**，没有立绘、没有背景图。
##
## 流程：
##   森林 → 还要选一个初始元素微精灵（main_menu），然后进森林关卡
##   其余 → 直接进游戏（守护神/主角由维度表决定）
##   圣殿 → 最终 BOSS 的地方；通关任意一个维度后解锁，可直接点进（带已通关维度里排最后的那位主角）

const COLS := 3
const ENTRY_SIZE := Vector2(300, 112)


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
	hint.text = "每个维度住着一位主角。森林的主角还要选两次角色，其余维度直接开始。"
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
		grid.add_child(_entry(d))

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
	if Dimensions.select(id).is_empty():
		return
	if id == Dimensions.TEMPLE_ID:
		_enter_temple()
		return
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
	SaveSystem.request_load()
	get_tree().change_scene_to_file(Dimensions.level_scene())


## 从维度界面直进圣殿（通关任一维度后解锁）。
## 带谁进本：TempleProgress.cleared_ids() 里排最后的那位（只有一个就是它）；一位都没通时按森林（普通法师）。
func _enter_temple() -> void:
	var src := temple_source()
	TempleProgress.source_dimension = src
	var sprite := Dimensions.hero_sprite(src)
	HeroStats.setup(sprite)
	if sprite != "":
		Mage.set_hero(Dimensions.hero_mage(src))
	else:
		Mage.set_loadout(0)
	GameState.reset_all()
	SaveSystem.delete_save()
	get_tree().change_scene_to_file("res://scenes/temple/temple.tscn")


func temple_source() -> String:
	var ids := TempleProgress.cleared_ids()
	return str(ids[ids.size() - 1]) if ids.size() > 0 else "forest"


func _flat(bg: Color, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(8)
	return s
