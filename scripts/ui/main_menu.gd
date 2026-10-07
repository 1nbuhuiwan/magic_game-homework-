extends Control
## 主魔法师选择。
##
## 背景是代码画的夜空，卡片外框也是画的，只靠 modulate 染成各属性色 —— 不是套参考图。
## 点卡片上的"选择"进入祝福界面。

const UI_DIR := "res://assets/sprites/ui"

@onready var card_row: HBoxContainer = $Layout/Cards


## 优先用从参考图抠出来的立绘（tools/cut_ref_sprites.py），
## 抠图不存在时退回自己画的那套。
func _hero_path(name: String) -> String:
	var cut := "%s/ref_hero_%s.png" % [UI_DIR, name]
	if ResourceLoader.exists(cut):
		return cut
	return "%s/hero_%s.png" % [UI_DIR, name]


func _ready() -> void:
	for i in Mage.all.size():
		card_row.add_child(_make_card(Mage.all[i], i))
	# 有存档才给「继续游戏」——直接接回第一关，不用重选法师。
	if SaveSystem.has_save():
		var continue_button := Button.new()
		continue_button.text = "继续游戏（上一局的存档）"
		continue_button.custom_minimum_size = Vector2(0, 46)
		continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		continue_button.add_theme_font_size_override("font_size", 19)
		continue_button.add_theme_stylebox_override("normal", _btn(Color(0.20, 0.16, 0.30)))
		continue_button.add_theme_stylebox_override("hover", _btn(Color(0.30, 0.24, 0.42)))
		continue_button.add_theme_stylebox_override("pressed", _btn(Color(0.38, 0.30, 0.52)))
		continue_button.pressed.connect(_continue)
		$Layout.add_child(continue_button)


func _continue() -> void:
	SaveSystem.request_load()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _make_card(mage: MageData, index: int) -> Control:
	var element: int = mage.spell.element if mage.spell != null else Elements.Kind.ARCANE
	var palette := Elements.palette_name(element)
	var color := Elements.ui_color(element)

	var card := Control.new()
	card.custom_minimum_size = Vector2(238, 400)

	var frame := TextureRect.new()
	frame.texture = load("%s/card_frame.png" % UI_DIR)
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.anchor_right = 1.0
	frame.anchor_bottom = 1.0
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.modulate = color.lightened(0.2)
	card.add_child(frame)

	var lines := VBoxContainer.new()
	lines.anchor_right = 1.0
	lines.anchor_bottom = 1.0
	lines.offset_left = 20.0
	lines.offset_top = 20.0
	lines.offset_right = -20.0
	lines.offset_bottom = -18.0
	lines.add_theme_constant_override("separation", 6)
	card.add_child(lines)

	var hero := TextureRect.new()
	hero.texture = load(_hero_path(palette))
	hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hero.custom_minimum_size = Vector2(0, 190)
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lines.add_child(hero)

	var title := Label.new()
	title.text = mage.display_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_color", color.lightened(0.38))
	title.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.1))
	title.add_theme_constant_override("outline_size", 6)
	lines.add_child(title)

	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 10)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_child(stats)
	stats.add_child(_stat("attack", "攻击", mage.attack))
	stats.add_child(_stat("defense", "防御", mage.defense))
	stats.add_child(_stat("speed", "速度", mage.speed))

	var header := Label.new()
	header.text = "— 专属技能 —"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 12)
	header.add_theme_color_override("font_color", Color(0.78, 0.75, 0.85))
	lines.add_child(header)

	var glyphs := HBoxContainer.new()
	glyphs.add_theme_constant_override("separation", 4)
	glyphs.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_child(glyphs)
	for i in 3:
		var glyph := TextureRect.new()
		glyph.texture = load("%s/glyph_%s_%d.png" % [UI_DIR, palette, i])
		glyph.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		glyph.custom_minimum_size = Vector2(46, 46)
		glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyphs.add_child(glyph)
		if i < mage.skill_names.size():
			glyph.tooltip_text = mage.skill_names[i]

	if mage.skill_names.size() > 0:
		var names := Label.new()
		names.text = " ".join(mage.skill_names)
		names.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		names.add_theme_font_size_override("font_size", 11)
		names.add_theme_color_override("font_color", Color(0.72, 0.7, 0.8))
		lines.add_child(names)

	var button := Button.new()
	button.text = "选择"
	button.custom_minimum_size = Vector2(0, 40)
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_stylebox_override("normal", _btn(color.darkened(0.5)))
	button.add_theme_stylebox_override("hover", _btn(color.darkened(0.25)))
	button.add_theme_stylebox_override("pressed", _btn(color.darkened(0.15)))
	button.pressed.connect(_choose.bind(index))
	lines.add_child(button)
	return card


func _btn(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(1, 1, 1, 0.55)
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_right = 6
	style.corner_radius_bottom_left = 6
	return style


func _stat(icon: String, label: String, value: int) -> Control:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	var mark := TextureRect.new()
	mark.texture = load("%s/stat_%s.png" % [UI_DIR, icon])
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mark.custom_minimum_size = Vector2(0, 20)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(mark)
	var text := Label.new()
	text.text = "%s %d" % [label, value]
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", 12)
	row.add_child(text)
	return row


func _choose(index: int) -> void:
	Mage.set_loadout(index, -1)
	get_tree().change_scene_to_file("res://scenes/ui/blessing_menu.tscn")
