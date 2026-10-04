extends Control
## 主魔法师选择：四张立牌并排，每张一个法师。
##
## 卡片是从 resources/mages/ 扫出来的，加一位法师不用改这个界面。
## 点"选择"进入祝福选择界面。

const UI_DIR := "res://assets/sprites/ui"

@onready var card_row: HBoxContainer = $Layout/Cards


func _ready() -> void:
	for i in Mage.all.size():
		card_row.add_child(_make_card(Mage.all[i], i))


func _make_card(mage: MageData, index: int) -> Control:
	var element: int = mage.spell.element if mage.spell != null else Elements.Kind.ARCANE
	var palette := Elements.palette_name(element)
	var color := Elements.ui_color(element)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(248, 0)
	card.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # 别被容器拉满整屏高
	card.add_theme_stylebox_override("panel", _frame(color))

	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 8)
	card.add_child(lines)

	var hero := TextureRect.new()
	hero.texture = load("%s/hero_%s.png" % [UI_DIR, palette])
	hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hero.custom_minimum_size = Vector2(0, 150)
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lines.add_child(hero)

	var title := Label.new()
	title.text = mage.display_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", color.lightened(0.3))
	lines.add_child(title)

	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 12)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_child(stats)
	stats.add_child(_stat("attack", "攻击", mage.attack))
	stats.add_child(_stat("defense", "防御", mage.defense))
	stats.add_child(_stat("speed", "速度", mage.speed))

	var header := Label.new()
	header.text = "— 专属技能 —"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 13)
	header.add_theme_color_override("font_color", Color(0.75, 0.72, 0.82))
	lines.add_child(header)

	var glyphs := HBoxContainer.new()
	glyphs.add_theme_constant_override("separation", 6)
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
		names.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		names.add_theme_font_size_override("font_size", 12)
		names.add_theme_color_override("font_color", Color(0.7, 0.68, 0.76))
		lines.add_child(names)

	var button := Button.new()
	button.text = "选择"
	button.custom_minimum_size = Vector2(0, 44)
	button.add_theme_font_size_override("font_size", 20)
	var flat := _frame(color)
	flat.bg_color = color.darkened(0.45)
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, flat)
	button.pressed.connect(_choose.bind(index))
	lines.add_child(button)
	return card


func _frame(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.09, 0.17, 0.96)
	style.border_width_left = 4
	style.border_width_top = 4
	style.border_width_right = 4
	style.border_width_bottom = 4
	style.border_color = color
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_right = 10
	style.corner_radius_bottom_left = 10
	style.content_margin_left = 12
	style.content_margin_top = 12
	style.content_margin_right = 12
	style.content_margin_bottom = 12
	return style


func _stat(icon: String, label: String, value: int) -> Control:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	var mark := TextureRect.new()
	mark.texture = load("%s/stat_%s.png" % [UI_DIR, icon])
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mark.custom_minimum_size = Vector2(0, 22)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(mark)
	var text := Label.new()
	text.text = "%s %d" % [label, value]
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", 13)
	row.add_child(text)
	return row


func _choose(index: int) -> void:
	Mage.set_loadout(index, -1)
	get_tree().change_scene_to_file("res://scenes/ui/blessing_menu.tscn")
