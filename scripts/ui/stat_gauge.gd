extends Control
## 一条生存数值：**弧形表盘** + 指针 + 一行字。
##
## 弧上亮着的那一段是安全区（耐受范围），指针指当前值。
## 所以「现在安不安全」不用读数字，扫一眼指针在不在亮区里就行。
##
## 颜色从 SurvivalStat 上取，加新数值不用改这个脚本。

@export var stat_id: String = ""
@export var title: String = ""

const START_DEG := 135.0
const SWEEP_DEG := 270.0
const THICKNESS := 7.0

@onready var caption: Label = $Caption

var _stat: SurvivalStat = null


func _ready() -> void:
	_stat = Survival.get_stat(stat_id)
	if _stat == null:
		push_warning("StatGauge 找不到数值：%s" % stat_id)
		return
	caption.text = title
	queue_redraw()


func _process(_delta: float) -> void:
	if _stat != null:
		queue_redraw()


func _angle_for(value: float) -> float:
	return deg_to_rad(START_DEG + SWEEP_DEG * clampf(value / 100.0, 0.0, 1.0))


func _draw() -> void:
	if _stat == null:
		return
	var center := Vector2(size.x * 0.5, size.y * 0.52)
	var radius := minf(size.x, size.y * 1.15) * 0.40
	var points := 48

	# 底色弧：整条轨道
	draw_arc(center, radius, _angle_for(0.0), _angle_for(100.0), points,
			Color(0.16, 0.13, 0.20, 0.9), THICKNESS, true)
	# 安全区：耐受范围那一段，亮起来
	draw_arc(center, radius, _angle_for(_stat.lower_bound()), _angle_for(_stat.upper_bound()),
			points, _stat.color_mid, THICKNESS, true)

	# 出界时把危险的那半段染成警告色
	var over := _stat.over_severity()
	var under := _stat.under_severity()
	if over > 0.0:
		draw_arc(center, radius, _angle_for(maxf(_stat.upper_bound(), _stat.value - 12.0)),
				_angle_for(_stat.value), 12, _stat.color_high, THICKNESS, true)
	elif under > 0.0:
		draw_arc(center, radius, _angle_for(_stat.value),
				_angle_for(minf(_stat.lower_bound(), _stat.value + 12.0)),
				12, _stat.color_low, THICKNESS, true)

	# 指针
	var a := _angle_for(_stat.value)
	var dir := Vector2(cos(a), sin(a))
	var tip := center + dir * (radius - THICKNESS * 0.5)
	var tail := center + dir * (radius * 0.42)
	draw_line(tail, tip, Color(1.0, 0.88, 0.45), 2.5, true)
	draw_circle(tip, 3.0, Color(1.0, 0.92, 0.55))

	# 中间的数字
	var font := ThemeDB.fallback_font
	var text := str(roundi(_stat.value))
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(font, center - Vector2(w * 0.5, -5), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.96, 0.94, 1.0))
