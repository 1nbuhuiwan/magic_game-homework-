extends Control
## 维度主角的一条专属数值：弧形表盘 + 指针 + 数字。
##
## 和 `stat_gauge` 长得一样、摆在同一排位置，只是数据从 `HeroStats` 来。
## 专属数值没有"安全区"，所以弧上画的是**已经攒了多少**；
## 骨龄那条额外画一根阈值刻度（过线就开始变慢、掉骨密度）。

@export var stat_id: String = ""
@export var title: String = ""

const START_DEG := 135.0
const SWEEP_DEG := 270.0
const THICKNESS := 7.0
const BASE_TEX := preload("res://assets/ui/hud/gauge_base_72.png")
const NEEDLE_TEX := preload("res://assets/ui/hud/gauge_needle_gold_6x26.png")

@onready var caption: Label = $Caption


func _ready() -> void:
	caption.text = title
	if HeroStats.defs.has(stat_id):
		caption.add_theme_color_override("font_color", HeroStats.defs[stat_id]["color"])
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()


func _angle_for(value: float) -> float:
	return deg_to_rad(START_DEG + SWEEP_DEG * clampf(value / 100.0, 0.0, 1.0))


func _draw() -> void:
	if not HeroStats.defs.has(stat_id):
		return
	var color: Color = HeroStats.defs[stat_id]["color"]
	var value := HeroStats.value(stat_id)
	var center := Vector2(size.x * 0.5, size.y * 0.52)
	var radius := minf(size.x, size.y * 1.15) * 0.40
	var points := 48

	# 表盘面 + 旋转 180° 的底图（缺口在下方）
	draw_circle(center, 22.0, Color(0.11, 0.08, 0.14))
	draw_arc(center, 21.4, 0.0, TAU, 48, Color(0.22, 0.17, 0.27), 1.0, true)
	draw_set_transform(Vector2(size.x * 0.5, size.y * 0.5), PI, Vector2.ONE)
	draw_texture(BASE_TEX, -Vector2(size.x * 0.5, size.y * 0.5))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 轨道 + 已经攒到的那一段
	draw_arc(center, radius, _angle_for(0.0), _angle_for(100.0), points,
			Color(0.16, 0.13, 0.20, 0.9), THICKNESS, true)
	draw_arc(center, radius, _angle_for(0.0), _angle_for(value), points,
			color, THICKNESS, true)

	# 骨龄的阈值刻度：过线之后移速掉、骨密度也开始掉
	if stat_id == "bone_age":
		var ta := _angle_for(HeroStats.BONE_AGE_THRESHOLD)
		var tdir := Vector2(cos(ta), sin(ta))
		draw_line(center + tdir * (radius - THICKNESS * 1.1),
				center + tdir * (radius + THICKNESS * 1.1),
				Color(1.0, 0.62, 0.40, 0.95), 2.0, true)

	# v11 金色指针
	var a := _angle_for(value)
	draw_set_transform(center, a + PI * 0.5, Vector2.ONE)
	draw_texture(NEEDLE_TEX, Vector2(-3.0, -26.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 中间的数字
	var font := ThemeDB.fallback_font
	var text := str(roundi(value))
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(font, center - Vector2(w * 0.5, -5), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.96, 0.94, 1.0))
