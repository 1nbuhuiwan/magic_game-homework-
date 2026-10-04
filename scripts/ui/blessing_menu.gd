extends Control
## 魔法师祝福选择：石头房间，四位法师站成一排，选中的脚下发亮。
##
## 上一步已经定好了主魔法师（存在 Mage 单例里），这里只改祝福。

const UI_DIR := "res://assets/sprites/ui"

@onready var stage: HBoxContainer = $Layout/Stage

var _selected: int = -1
var _figures: Array[Control] = []
var _heroes: Array[TextureRect] = []
var _tiles: Array[TextureRect] = []


func _ready() -> void:
	for i in Mage.all.size():
		var figure := _make_figure(Mage.all[i], i)
		stage.add_child(figure)
	# 默认不选祝福，让玩家自己挑；也可以按"跳过祝福"直接开始。
	_refresh()


func _make_figure(mage: MageData, index: int) -> Control:
	var element: int = mage.spell.element if mage.spell != null else Elements.Kind.ARCANE
	var palette := Elements.palette_name(element)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.gui_input.connect(_on_figure_input.bind(index))

	var hero := TextureRect.new()
	hero.texture = load("%s/hero_%s.png" % [UI_DIR, palette])
	hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hero.custom_minimum_size = Vector2(132, 180)
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(hero)
	_heroes.append(hero)

	var tile := TextureRect.new()
	tile.texture = load("%s/tile_mark.png" % UI_DIR)
	tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tile.custom_minimum_size = Vector2(0, 40)
	tile.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tile.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tile)
	_tiles.append(tile)

	var name_label := Label.new()
	name_label.text = mage.display_name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 19)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(name_label)

	_figures.append(box)
	return box


func _on_figure_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed:
		_selected = index
		_refresh()


func _refresh() -> void:
	for i in _figures.size():
		var picked := i == _selected
		_figures[i].modulate = Color.WHITE if picked else Color(0.58, 0.56, 0.66)
		_tiles[i].modulate = Color(1.3, 1.2, 0.7) if picked else Color(0.5, 0.5, 0.55)
		_figures[i].scale = Vector2(1.1, 1.1) if picked else Vector2.ONE


func _on_start() -> void:
	Mage.set_loadout(Mage.primary_index, _selected)
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_skip() -> void:
	Mage.set_loadout(Mage.primary_index, -1)
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_back() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
