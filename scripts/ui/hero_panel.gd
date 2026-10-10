extends Control
## 主角专属数值面板（左上角）。
##
## 森林那套法师没有专属数值，面板会自己藏起来。
## 名字和数字用 Label（走项目的中文字体），条子在 _draw 里画。

const ROW_H := 30.0
const BAR_X := 96.0
const BAR_W := 150.0
const BAR_H := 9.0
const TOP := 30.0

var _names: Array[Label] = []
var _values: Array[Label] = []
var _ids: Array[String] = []
var _status: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(340, 160)
	size = Vector2(340, 160)
	_rebuild_labels()
	HeroStats.changed.connect(_on_changed)
	_refresh()


func _process(_delta: float) -> void:
	# 数值每秒都在动，直接每帧重画。藏起来时不跑。
	if visible:
		_refresh()


func _rebuild_labels() -> void:
	for l in _names:
		l.queue_free()
	for l in _values:
		l.queue_free()
	_names.clear()
	_values.clear()
	_ids.clear()
	for id in HeroStats.defs:
		var def: Dictionary = HeroStats.defs[id]
		var i := _ids.size()
		_ids.append(str(id))
		var name_label := _make_label(Vector2(10, TOP + i * ROW_H), Vector2(84, 22), 14,
				Color(0.92, 0.90, 0.96), HORIZONTAL_ALIGNMENT_LEFT)
		name_label.text = str(def["label"])
		_names.append(name_label)
		var value_label := _make_label(
				Vector2(BAR_X + BAR_W + 8, TOP + i * ROW_H), Vector2(70, 22), 14,
				Color(1.0, 0.94, 0.78), HORIZONTAL_ALIGNMENT_LEFT)
		_values.append(value_label)
	if _status == null:
		_status = _make_label(Vector2(10, TOP + 3 * ROW_H + 2), Vector2(320, 22), 14,
				Color(1.0, 0.72, 0.66), HORIZONTAL_ALIGNMENT_LEFT)


func _make_label(at: Vector2, box: Vector2, font_size: int, color: Color,
		align: int) -> Label:
	var l := Label.new()
	l.position = at
	l.size = box
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.1))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _on_changed() -> void:
	_rebuild_labels()
	_refresh()


func _refresh() -> void:
	visible = HeroStats.active()
	if not visible:
		return
	var i := 0
	for id in _ids:
		if HeroStats.defs.has(id):
			var def: Dictionary = HeroStats.defs[id]
			_values[i].text = "%.0f" % HeroStats.value(id)
			_values[i].add_theme_color_override("font_color", def["color"])
		i += 1
	_status.text = HeroStats.status_text()
	# Q 的冷却也报一下，不然玩家不知道腐坏魔法好没好
	if HeroStats.hero_id == "skeleton":
		var cd := HeroStats.decay_cooldown_left()
		_status.text += ("　　Q 腐坏：就绪" if cd <= 0.0
				else "　　Q 腐坏：%.1fs" % cd)
	queue_redraw()


func _draw() -> void:
	if not HeroStats.active():
		return
	draw_rect(Rect2(0, 0, size.x, size.y), Color(0.06, 0.05, 0.09, 0.45), true)
	var i := 0
	for id in _ids:
		var def: Dictionary = HeroStats.defs[id]
		var y := TOP + i * ROW_H + 17.0
		draw_rect(Rect2(BAR_X, y, BAR_W, BAR_H), Color(0.16, 0.14, 0.20, 0.95), true)
		var w := BAR_W * clampf(HeroStats.value(id) / 100.0, 0.0, 1.0)
		draw_rect(Rect2(BAR_X, y, w, BAR_H), def["color"], true)
		# 骨龄的阈值线：过线就开始掉骨密度、变慢
		if str(id) == "bone_age":
			var tx := BAR_X + BAR_W * HeroStats.BONE_AGE_THRESHOLD / 100.0
			draw_line(Vector2(tx, y - 3), Vector2(tx, y + BAR_H + 3),
					Color(1.0, 0.62, 0.4, 0.9), 2.0, true)
		i += 1
