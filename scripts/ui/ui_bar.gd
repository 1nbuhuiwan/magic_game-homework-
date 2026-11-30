class_name UIBar
extends Control
## 用 UI Kit 的整条 bar 图做底，再用 TextureProgressBar 裁出当前比例。

var max_value: float = 100.0:
	set(v):
		max_value = v
		if _fill != null:
			_fill.max_value = v
var value: float = 100.0:
	set(v):
		value = v
		if _fill != null:
			_fill.value = v

var _fill: TextureProgressBar

func setup(kind: String, box: Vector2) -> void:
	custom_minimum_size = box
	size = box
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := UITheme.bar_tex(kind)
	var bg := TextureRect.new()
	bg.texture = tex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.size = box
	bg.modulate = Color(0.34, 0.28, 0.40, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_fill = TextureProgressBar.new()
	_fill.texture_progress = tex
	_fill.size = box
	_fill.max_value = max_value
	_fill.value = value
	_fill.fill_mode = TextureProgressBar.FILL_LEFT_TO_RIGHT
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fill)
