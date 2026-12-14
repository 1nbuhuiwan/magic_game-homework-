class_name UIBar
extends Control
## 固定金属外框，按当前比例裁切内部色条。

var max_value := 100.0:
	set(v):
		max_value = v
		_refresh()
var value := 100.0:
	set(v):
		value = v
		_refresh()

var _fill: TextureProgressBar
var _readout: Label


func setup(kind: String, box: Vector2) -> void:
	custom_minimum_size = box
	size = box
	mouse_filter = MOUSE_FILTER_IGNORE
	_fill = TextureProgressBar.new()
	_fill.texture_under = UITheme.tex("astrolabe/%s_base.png" % kind)
	_fill.texture_progress = UITheme.tex("astrolabe/%s_fill.png" % kind)
	_fill.size = box
	_fill.step = 0
	_fill.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_fill)
	if kind != "boss":
		var icon := TextureRect.new()
		icon.texture = UITheme.tex("astrolabe/heart.png" if kind == "hp" else "astrolabe/mana.png")
		icon.position = Vector2(11, 2)
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(icon)
		_readout = Label.new()
		_readout.name = "Readout"
		_readout.size = box
		_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_readout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_readout.add_theme_font_size_override("font_size", 15)
		_readout.add_theme_color_override("font_outline_color", Color("#100e24"))
		_readout.add_theme_constant_override("outline_size", 4)
		add_child(_readout)
	_refresh()


func _refresh() -> void:
	if _fill != null:
		_fill.max_value = max_value
		_fill.value = value
	if _readout != null:
		_readout.text = "%d / %d" % [ceili(value), ceili(max_value)]
