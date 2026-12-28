extends Control
## 共享表盘。生存数值显示耐受范围，维度主角按当前值填色。

@export var stat_id: String = ""
@export var title: String = ""

const FACE := preload("res://assets/ui/astrolabe/dial.png")
const ALERT := preload("res://assets/ui/astrolabe/alert.png")
const CENTER := Vector2(59, 58)
const TRACK := Color("#373450")
const SAFE := Color("#56edbf")
const ACCENTS := {
	"temperature": Color("#ffbd63"), "humidity": Color("#74eaff"), "sanity": Color("#d1afff"),
}
const ALIASES := {"wet": "humidity", "water_temp": "temperature"}

@onready var caption: Label = $Caption
@onready var number: Label = $Value

var _stat: SurvivalStat
var _icon: Texture2D
var _value := -1.0
var _low := 0.0
var _high := 100.0
var _accent: Color
var _warning := ""


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stat = Survival.get_stat(stat_id)
	if _stat != null:
		_accent = ACCENTS.get(stat_id, _stat.color_mid)
	elif HeroStats.defs.has(stat_id):
		_accent = HeroStats.defs[stat_id]["color"]
	else:
		return
	var icon_path := "res://assets/ui/astrolabe/%s.png" % ALIASES.get(stat_id, stat_id)
	if ResourceLoader.exists(icon_path):
		_icon = load(icon_path)
	_refresh()


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		_refresh()


func _refresh() -> void:
	var current := HeroStats.value(stat_id)
	var low := 0.0
	var high := 100.0
	var warning := ""
	if _stat != null:
		current = _stat.value
		low = _stat.lower_bound()
		high = _stat.upper_bound()
		if not _stat.in_band():
			warning = _stat.under_name if current < low else _stat.over_name
	if current == _value and _low == low and _high == high and _warning == warning:
		return
	_value = current
	_low = low
	_high = high
	_warning = warning
	# 与安全区同侧取整，避免刚出界时读数仍落在标示范围内。
	var reading := roundi(current)
	if _stat != null:
		if warning.is_empty():
			reading = clampi(reading, ceili(low), floori(high))
		else:
			reading = floori(current) if current < low else ceili(current)
	number.text = str(reading)
	caption.text = title if warning.is_empty() else warning
	caption.add_theme_color_override("font_color", _accent if warning.is_empty() else Color("#fff4bd"))
	tooltip_text = "%s  %d" % [title, reading]
	if _stat != null:
		tooltip_text += "    安全区  %d – %d" % [ceili(low), floori(high)]
	queue_redraw()


func _angle(value: float) -> float:
	return deg_to_rad(135.0 + 2.7 * clampf(value, 0.0, 100.0))


func _arc(a: float, b: float, color: Color) -> void:
	if b <= a:
		return
	draw_arc(CENTER, 43, _angle(a), _angle(b), 80, color.darkened(0.34), 9.0, true)
	draw_arc(CENTER, 44, _angle(a), _angle(b), 80, color, 5.0, true)


func _mark(at: float, color: Color) -> void:
	var axis := Vector2.from_angle(_angle(at))
	draw_line(CENTER + axis * 37, CENTER + axis * 49, Color("#14132a"), 4.0, true)
	draw_line(CENTER + axis * 37, CENTER + axis * 49, color, 2.0, true)


func _draw() -> void:
	draw_texture(FACE, Vector2.ZERO)
	if _icon:
		draw_texture(_icon, Vector2(43, 30))
	if _stat:
		_arc(0, _low, _stat.color_low.lerp(TRACK, 0.52))
		_arc(_low, _high, SAFE)
		_arc(_high, 100, _stat.color_high.lerp(TRACK, 0.52))
		if not _warning.is_empty():
			_arc(_value, _low, _stat.color_low)
			_arc(_high, _value, _stat.color_high)
			draw_texture(ALERT, Vector2.ZERO)
		_mark(_low, Color("#eaffdb"))
		_mark(_high, Color("#eaffdb"))
	else:
		_arc(0, 100, TRACK)
		_arc(0, _value, _accent)
		if stat_id == "bone_age":
			_mark(HeroStats.BONE_AGE_THRESHOLD, Color("#ff865b"))
	# 指针停在刻度内沿，不穿过图标或数值。
	draw_set_transform(CENTER, _angle(_value))
	draw_colored_polygon(PackedVector2Array([Vector2(30, 0), Vector2(50, -8),
			Vector2(54, 0), Vector2(50, 8)]), Color("#151024"))
	draw_colored_polygon(PackedVector2Array([Vector2(33, 0), Vector2(49, -6),
			Vector2(52, 0), Vector2(49, 6)]), Color("#ffb340"))
	draw_colored_polygon(PackedVector2Array([Vector2(33, 0), Vector2(49, -5),
			Vector2(50, 0)]), Color("#fffbd0"))
	draw_set_transform(Vector2.ZERO, 0.0)
