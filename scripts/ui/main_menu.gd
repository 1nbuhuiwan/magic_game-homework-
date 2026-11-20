extends Control
## 森林开局：只选一个初始元素微精灵的加护。
## 旧的“四法师卡 + 祝福法师”链已删除。

const FOREST_SCENE := "res://scenes/forest/forest_level.tscn"

@onready var card_row: HBoxContainer = $Layout/Cards


func _ready() -> void:
	for i in Mage.all.size():
		card_row.add_child(_make_card(Mage.all[i], i))
	var back := Button.new()
	back.text = "返回 · 重选维度"
	back.custom_minimum_size = Vector2(0, 40)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.add_theme_font_size_override("font_size", 17)
	back.add_theme_stylebox_override("normal", _btn(Color(0.18, 0.18, 0.24)))
	back.add_theme_stylebox_override("hover", _btn(Color(0.26, 0.26, 0.34)))
	back.add_theme_stylebox_override("pressed", _btn(Color(0.32, 0.32, 0.42)))
	back.pressed.connect(_back)
	$Layout.add_child(back)


func _back() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/dimension_menu.tscn")


func _make_card(mage: MageData, index: int) -> Control:
	var element: int = mage.spell.element if mage.spell != null else Elements.Kind.NONE
	var color := Elements.ui_color(element)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(250, 360)
	var style := StyleBoxFlat.new()
	style.bg_color = color.darkened(0.58)
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.border_color = color.lightened(0.35)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.set("theme_override_constants/separation", 10)
	panel.add_child(box)
	var title := Label.new()
	title.text = mage.display_name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", color.lightened(0.45))
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08))
	title.add_theme_constant_override("outline_size", 6)
	box.add_child(title)
	var spell := Label.new()
	spell.text = "元素攻击：%s" % (mage.spell.display_name if mage.spell != null else "—")
	spell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spell.add_theme_font_size_override("font_size", 16)
	spell.add_theme_color_override("font_color", Color(0.92, 0.90, 0.98))
	box.add_child(spell)
	var desc := Label.new()
	desc.text = mage.description
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(220, 150)
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", Color(0.82, 0.80, 0.9))
	box.add_child(desc)
	var button := Button.new()
	button.text = "选择这个加护"
	button.custom_minimum_size = Vector2(0, 42)
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_stylebox_override("normal", _btn(color.darkened(0.3)))
	button.add_theme_stylebox_override("hover", _btn(color.darkened(0.12)))
	button.add_theme_stylebox_override("pressed", _btn(color))
	button.pressed.connect(_choose.bind(index))
	box.add_child(button)
	return panel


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


func _choose(index: int) -> void:
	Mage.set_loadout(index)
	Dimensions.select("forest")
	HeroStats.setup("")
	GameState.reset_all()
	SaveSystem.delete_save()
	get_tree().change_scene_to_file(FOREST_SCENE)
