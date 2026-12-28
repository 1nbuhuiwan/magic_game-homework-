extends Control
## 背包与武器附魔的自绘像素装饰层。
##
## 只画背景、面板框、星盘纹、宝石、角花与分隔线；文字和按钮都由 `book_ui.gd` 搭建。
## 坐标按 1600×900 基准写死，与战斗 HUD 的星盘/黄铜/青蓝宝石同一套配色。

const VARIANT_BAG := "bag"
const VARIANT_ENCHANT := "enchant"

const SCREEN := Vector2(1600.0, 900.0)
const BAG_RECT := Rect2(200.0, 28.0, 1200.0, 740.0)
const LEFT_PAGE := Rect2(232.0, 114.0, 544.0, 636.0)
const RIGHT_PAGE := Rect2(824.0, 114.0, 544.0, 636.0)
const DETAIL_RECT := Rect2(240.0, 780.0, 1120.0, 100.0)
const ENCHANT_RECT := Rect2(280.0, 30.0, 1040.0, 840.0)
const ENCHANT_DETAIL_RECT := Rect2(318.0, 730.0, 964.0, 82.0)

const C_NIGHT_TOP := Color("050a18")
const C_NIGHT_MID := Color("0a142b")
const C_NIGHT_BOT := Color("0d1b38")
const C_PANEL_BODY := Color("0b1730")
const C_PAGE_BODY := Color("0d1b37")
const C_PAGE_LINE := Color("2a4a79")
const C_PAGE_DIVIDER := Color("294a78")
const C_BRASS_DARK := Color("5b3d1c")
const C_BRASS_DEEP := Color("6b4821")
const C_BRASS := Color("9b7036")
const C_BRASS_MID := Color("b58540")
const C_BRASS_LIGHT := Color("c99a4e")
const C_GOLD_HI := Color("f2d58b")

var variant: String = VARIANT_BAG
var enchant_rows: int = 3


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	if variant == VARIANT_ENCHANT:
		_draw_enchant_backdrop()
	else:
		_draw_bag_backdrop()


# ── 背景与装饰 ─────────────────────────────────────────────────────────


func _screen_size() -> Vector2:
	return SCREEN if size.x < 1.0 or size.y < 1.0 else size


func _draw_night_sky(vp: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vp), C_NIGHT_TOP)
	var bands := 12
	var bh := ceilf(vp.y / float(bands))
	for i in bands:
		var t := float(i) / float(bands - 1)
		var col := C_NIGHT_TOP.lerp(C_NIGHT_MID, t * 2.0) if t < 0.5 \
				else C_NIGHT_MID.lerp(C_NIGHT_BOT, (t - 0.5) * 2.0)
		draw_rect(Rect2(0.0, floorf(float(i) * bh), vp.x, bh), col)
	_draw_stars(vp, 148, 73021, 1.0)


func _draw_stars(vp: Vector2, count: int, seed_value: int, dim: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for _i in count:
		var x := float(rng.randi_range(0, int(vp.x) - 6))
		var y := float(rng.randi_range(0, int(vp.y) - 6))
		var roll := rng.randi_range(0, 19)
		if roll == 0:
			var col := Color(0.86, 0.96, 1.0, 0.78 * dim)
			if rng.randi_range(0, 3) == 0:
				col = Color(1.0, 0.89, 0.58, 0.82 * dim)
			draw_rect(Rect2(x + 2.0, y, 2.0, 6.0), Color(col.r, col.g, col.b, col.a * 0.45))
			draw_rect(Rect2(x, y + 2.0, 6.0, 2.0), Color(col.r, col.g, col.b, col.a * 0.45))
			draw_rect(Rect2(x + 2.0, y + 2.0, 2.0, 2.0), col)
		elif roll <= 3:
			draw_rect(Rect2(x, y, 2.0, 2.0), Color(0.66, 0.82, 1.0, 0.52 * dim))
		elif roll <= 6:
			draw_rect(Rect2(x, y, 1.0, 1.0), Color(1.0, 0.84, 0.55, 0.5 * dim))
		else:
			draw_rect(Rect2(x, y, 1.0, 1.0), Color(0.76, 0.86, 1.0, 0.32 * dim))


func _draw_astrolabe_rings(c: Vector2, alpha_scale: float) -> void:
	var ring := Color(0.91, 0.78, 0.47, 0.16 * alpha_scale)
	draw_polyline(_circle_points(c, 628.0, 96), ring, 1.0)
	draw_polyline(_circle_points(c, 644.0, 96),
			Color(0.25, 0.82, 0.90, 0.11 * alpha_scale), 1.0)
	draw_polyline(_circle_points(c, 680.0, 112), ring, 1.0)
	for i in 36:
		var ang := TAU * float(i) / 36.0
		var dir := Vector2(cos(ang), sin(ang))
		var r1 := 690.0 if i % 3 != 0 else 702.0
		draw_line(c + dir * 680.0, c + dir * r1,
				Color(0.91, 0.78, 0.47, 0.15 * alpha_scale), 1.0)
	for i in 4:
		var ang := TAU * float(i) / 4.0
		var p := c + Vector2(cos(ang), sin(ang)) * 644.0
		_draw_gem(p, 4.0, 0.8 * alpha_scale)
	# 屏幕四角的星盘小弧与角钉
	var corners: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(1600.0, 0.0),
			Vector2(0.0, 900.0), Vector2(1600.0, 900.0)]
	for corner in corners:
		var sx := 1.0 if corner.x < 800.0 else -1.0
		var sy := 1.0 if corner.y < 450.0 else -1.0
		var cc := corner
		draw_polyline(_arc_points(cc, 118.0, 0.0, PI * 0.5, 14, sx, sy),
				Color(0.91, 0.78, 0.47, 0.13 * alpha_scale), 1.0)
		draw_polyline(_arc_points(cc, 132.0, 0.0, PI * 0.5, 14, sx, sy),
				Color(0.25, 0.82, 0.90, 0.09 * alpha_scale), 1.0)
		for j in 4:
			var p2 := _arc_point(cc, 118.0, float(j) * PI / 6.0, sx, sy)
			draw_rect(Rect2(floorf(p2.x), floorf(p2.y), 2.0, 2.0),
					Color(1.0, 0.88, 0.58, 0.38 * alpha_scale))


func _draw_bag_backdrop() -> void:
	var vp := _screen_size()
	_draw_night_sky(vp)
	_draw_astrolabe_rings(Vector2(vp.x * 0.5, 398.0), 1.0)
	_draw_panel_frame(BAG_RECT)
	_draw_spine()
	_draw_page(LEFT_PAGE)
	_draw_page(RIGHT_PAGE)
	_draw_panel_corners(BAG_RECT)
	_draw_panel_gems(BAG_RECT)
	_draw_header_ornament(800.0, 62.0, 264.0, 96.0)
	_draw_detail_frame(DETAIL_RECT)


func _enchant_rect() -> Rect2:
	var rows := clampi(enchant_rows, 1, 3)
	var h := 474.0 + 122.0 * float(rows)
	return Rect2(280.0, 450.0 - h * 0.5, 1040.0, h)


func _enchant_detail_rect() -> Rect2:
	var rows := clampi(enchant_rows, 1, 3)
	var rect := _enchant_rect()
	return Rect2(318.0, rect.position.y + 334.0 + 122.0 * float(rows), 964.0, 82.0)


func _draw_enchant_backdrop() -> void:
	var vp := _screen_size()
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.015, 0.025, 0.06, 0.8))
	_draw_stars(vp, 90, 99103, 0.5)
	var rect := _enchant_rect()
	_draw_astrolabe_rings(Vector2(vp.x * 0.5, 420.0), 0.75)
	_draw_panel_frame(rect)
	_draw_panel_corners(rect)
	_draw_panel_gems(rect)
	_draw_header_ornament(800.0, rect.position.y + 36.0, 186.0, 92.0)
	# 面板内的淡星盘
	var c := Vector2(800.0, rect.get_center().y)
	var r1 := minf(312.0, rect.size.y * 0.5 - 24.0)
	var r2 := minf(242.0, r1 * 0.78)
	draw_polyline(_circle_points(c, r1, 56), Color(0.42, 0.64, 0.88, 0.055), 1.0)
	draw_polyline(_circle_points(c, r2, 48), Color(0.42, 0.64, 0.88, 0.05), 1.0)
	for i in 12:
		var ang := TAU * float(i) / 12.0
		var p := c + Vector2(cos(ang), sin(ang)) * r2
		draw_rect(Rect2(floorf(p.x), floorf(p.y), 2.0, 2.0),
				Color(0.86, 0.78, 0.54, 0.16))
	var header_y := rect.position.y + 90.0
	var section_y := rect.position.y + 296.0
	draw_line(Vector2(318.0, header_y), Vector2(1282.0, header_y),
			Color(0.26, 0.44, 0.70, 0.6), 1.0)
	draw_line(Vector2(318.0, header_y + 1.0), Vector2(1282.0, header_y + 1.0),
			Color(0.03, 0.06, 0.13, 0.9), 1.0)
	draw_line(Vector2(318.0, section_y), Vector2(1282.0, section_y),
			Color(0.26, 0.44, 0.70, 0.6), 1.0)
	draw_line(Vector2(318.0, section_y + 1.0), Vector2(1282.0, section_y + 1.0),
			Color(0.03, 0.06, 0.13, 0.9), 1.0)
	_draw_small_diamond(Vector2(800.0, section_y), 3.0, C_BRASS_LIGHT)
	_draw_detail_frame_inner(_enchant_detail_rect(), 398.0, 970.0)


# ── 面板与页面 ─────────────────────────────────────────────────────────


func _draw_panel_frame(rect: Rect2) -> void:
	# 阶梯状阴影
	_fill_chamfer(Rect2(rect.position + Vector2(10.0, 12.0), rect.size).grow(2.0), 20.0,
			Color(0.0, 0.0, 0.0, 0.42))
	_fill_chamfer(Rect2(rect.position + Vector2(4.0, 5.0), rect.size).grow(4.0), 18.0,
			Color(0.0, 0.0, 0.0, 0.34))
	# 分层黄铜边
	_fill_chamfer(rect.grow(6.0), 20.0, Color("070b16"))
	_fill_chamfer(rect.grow(4.0), 19.0, Color("4d3419"))
	_fill_chamfer(rect.grow(3.0), 19.0, C_BRASS_DEEP)
	_fill_chamfer(rect.grow(1.0), 18.0, C_BRASS_LIGHT)
	_stroke_chamfer(rect.grow(2.0), 18.0, C_GOLD_HI, 1.0)
	_draw_frame_edges(rect.grow(1.0), 18.0, C_GOLD_HI, C_BRASS_DARK)
	# 深色内衬与主体
	_fill_chamfer(rect.grow(-2.0), 16.0, Color("24170c"))
	_fill_chamfer(rect.grow(-4.0), 15.0, C_PANEL_BODY)
	# 内层高光 / 暗线
	_draw_frame_edges(rect.grow(-5.0), 14.0, Color(0.20, 0.32, 0.52, 0.75),
			Color(0.02, 0.04, 0.09, 0.85))
	_stroke_chamfer(rect.grow(-10.0), 11.0, Color("2c4f82"), 1.0)
	_stroke_chamfer(rect.grow(-12.0), 10.0, Color(0.06, 0.11, 0.21, 0.9), 1.0)


func _draw_detail_frame(rect: Rect2) -> void:
	_fill_chamfer(Rect2(rect.position + Vector2(6.0, 6.0), rect.size), 12.0,
			Color(0.0, 0.0, 0.0, 0.45))
	_fill_chamfer(rect.grow(4.0), 14.0, Color("070b16"))
	_fill_chamfer(rect.grow(3.0), 13.0, C_BRASS_DEEP)
	_fill_chamfer(rect.grow(1.0), 12.0, C_BRASS_LIGHT)
	_draw_frame_edges(rect.grow(1.0), 12.0, C_GOLD_HI, C_BRASS_DARK)
	_fill_chamfer(rect.grow(-2.0), 10.0, Color("071023"))
	_fill_chamfer(rect.grow(-4.0), 9.0, Color("0a142b"))
	_stroke_chamfer(rect.grow(-7.0), 8.0, C_PAGE_DIVIDER, 1.0)
	# 图标栏 / 正文栏 / 动作栏分隔线
	draw_line(Vector2(rect.position.x + 96.0, rect.position.y + 14.0),
			Vector2(rect.position.x + 96.0, rect.end.y - 14.0),
			Color(0.16, 0.28, 0.46, 0.9), 1.0)
	draw_line(Vector2(rect.end.x - 300.0, rect.position.y + 14.0),
			Vector2(rect.end.x - 300.0, rect.end.y - 14.0),
			Color(0.16, 0.28, 0.46, 0.9), 1.0)
	_draw_soft_corners(rect.grow(-10.0), 12.0, Color(0.79, 0.60, 0.30, 0.55))
	_draw_gem(Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + 1.0), 4.0, 0.9)


func _draw_detail_frame_inner(rect: Rect2, divider_l: float, divider_r: float) -> void:
	_fill_chamfer(rect.grow(3.0), 11.0, Color("070b16"))
	_fill_chamfer(rect.grow(2.0), 10.0, C_BRASS_DEEP)
	_fill_chamfer(rect.grow(1.0), 10.0, C_BRASS_LIGHT)
	_draw_frame_edges(rect.grow(1.0), 10.0, C_GOLD_HI, C_BRASS_DARK)
	_fill_chamfer(rect.grow(-1.0), 9.0, Color("071023"))
	_fill_chamfer(rect.grow(-3.0), 8.0, Color("0a142b"))
	_stroke_chamfer(rect.grow(-5.0), 7.0, C_PAGE_DIVIDER, 1.0)
	draw_line(Vector2(divider_l, rect.position.y + 10.0),
			Vector2(divider_l, rect.end.y - 10.0), Color(0.16, 0.28, 0.46, 0.9), 1.0)
	draw_line(Vector2(divider_r, rect.position.y + 10.0),
			Vector2(divider_r, rect.end.y - 10.0), Color(0.16, 0.28, 0.46, 0.9), 1.0)
	_draw_soft_corners(rect.grow(-7.0), 10.0, Color(0.79, 0.60, 0.30, 0.5))


func _draw_page(page: Rect2) -> void:
	_fill_chamfer(page, 10.0, Color("1a2c4c"))
	_fill_chamfer(page.grow(-2.0), 9.0, C_PAGE_BODY)
	# 顶部受光
	draw_rect(Rect2(page.position.x + 14.0, page.position.y + 3.0,
			page.size.x - 28.0, 4.0), Color(0.10, 0.17, 0.30, 0.95))
	_stroke_chamfer(page, 10.0, C_PAGE_LINE, 1.0)
	_stroke_chamfer(page.grow(-3.0), 8.0, Color("162a4a"), 1.0)
	_draw_soft_corners(page.grow(-15.0), 16.0, Color(0.77, 0.59, 0.30, 0.38))
	# 页面淡星盘纹
	var c := Vector2(page.position.x + page.size.x * 0.5,
			page.position.y + page.size.y * 0.52)
	var page_radii: Array[float] = [198.0, 158.0, 118.0]
	for r in page_radii:
		draw_polyline(_circle_points(c, r, 48),
				Color(0.42, 0.64, 0.88, 0.07), 1.0)
	draw_line(Vector2(c.x - 210.0, c.y), Vector2(c.x + 210.0, c.y),
			Color(0.42, 0.64, 0.88, 0.045), 1.0)
	draw_line(Vector2(c.x, c.y - 210.0), Vector2(c.x, c.y + 210.0),
			Color(0.42, 0.64, 0.88, 0.045), 1.0)
	for i in 8:
		var ang := TAU * float(i) / 8.0
		var p := c + Vector2(cos(ang), sin(ang)) * 198.0
		draw_rect(Rect2(floorf(p.x), floorf(p.y), 2.0, 2.0),
				Color(1.0, 0.88, 0.58, 0.18))
	# 栏目标题分隔线
	var x0 := page.position.x + 14.0
	var x1 := page.end.x - 14.0
	var divider_ys: Array[float] = [page.position.y + 37.0, page.position.y + 165.0]
	for yy in divider_ys:
		draw_line(Vector2(x0, yy), Vector2(x1, yy), Color(0.26, 0.44, 0.70, 0.65), 1.0)
		draw_line(Vector2(x0, yy + 1.0), Vector2(x1, yy + 1.0),
				Color(0.03, 0.06, 0.13, 0.9), 1.0)
		_draw_small_diamond(Vector2(page.position.x + page.size.x * 0.5, yy),
				3.0, C_BRASS_LIGHT)


func _draw_spine() -> void:
	var x := 800.0
	var top := 114.0
	var h := 636.0
	draw_rect(Rect2(x - 13.0, top, 26.0, h), Color("08112a"))
	draw_rect(Rect2(x - 13.0, top, 1.0, h), C_BRASS_LIGHT)
	draw_rect(Rect2(x + 12.0, top, 1.0, h), C_BRASS_LIGHT)
	draw_rect(Rect2(x - 11.0, top, 1.0, h), Color("5b3d1c"))
	draw_rect(Rect2(x + 10.0, top, 1.0, h), Color("5b3d1c"))
	for i in 10:
		var y := 160.0 + float(i) * 54.0
		draw_rect(Rect2(x - 4.0, y, 8.0, 2.0), C_BRASS_MID)
		draw_rect(Rect2(x - 2.0, y + 2.0, 4.0, 2.0), C_BRASS_DEEP)
	_draw_small_diamond(Vector2(x, 246.0), 4.0, C_BRASS_LIGHT)
	_draw_gem(Vector2(x, 432.0), 7.0, 1.0)
	_draw_small_diamond(Vector2(x, 618.0), 4.0, C_BRASS_LIGHT)


func _draw_panel_corners(rect: Rect2) -> void:
	_draw_corner_ornament(rect.position, 1.0, 1.0)
	_draw_corner_ornament(Vector2(rect.end.x, rect.position.y), -1.0, 1.0)
	_draw_corner_ornament(Vector2(rect.position.x, rect.end.y), 1.0, -1.0)
	_draw_corner_ornament(rect.end, -1.0, -1.0)


func _draw_corner_ornament(origin: Vector2, sx: float, sy: float) -> void:
	_corner_rect(origin, sx, sy, 12.0, 16.0, 52.0, 5.0, C_BRASS_MID)
	_corner_rect(origin, sx, sy, 16.0, 12.0, 5.0, 52.0, C_BRASS_MID)
	_corner_rect(origin, sx, sy, 12.0, 16.0, 44.0, 1.0, C_GOLD_HI)
	_corner_rect(origin, sx, sy, 16.0, 12.0, 1.0, 44.0, C_GOLD_HI)
	_corner_rect(origin, sx, sy, 16.0, 20.0, 48.0, 1.0, C_BRASS_DARK)
	_corner_rect(origin, sx, sy, 20.0, 16.0, 1.0, 48.0, C_BRASS_DARK)
	# 末端小方饰
	_corner_rect(origin, sx, sy, 62.0, 15.0, 6.0, 7.0, C_BRASS_LIGHT)
	_corner_rect(origin, sx, sy, 15.0, 62.0, 7.0, 6.0, C_BRASS_LIGHT)
	_corner_rect(origin, sx, sy, 64.0, 17.0, 4.0, 3.0, C_BRASS_DARK)
	_corner_rect(origin, sx, sy, 17.0, 64.0, 3.0, 4.0, C_BRASS_DARK)
	# 卷草纹
	_corner_rect(origin, sx, sy, 25.0, 25.0, 15.0, 3.0, C_BRASS_MID)
	_corner_rect(origin, sx, sy, 25.0, 25.0, 3.0, 15.0, C_BRASS_MID)
	_corner_rect(origin, sx, sy, 25.0, 37.0, 10.0, 3.0, C_BRASS_LIGHT)
	_corner_rect(origin, sx, sy, 37.0, 28.0, 3.0, 12.0, C_BRASS_LIGHT)
	_corner_rect(origin, sx, sy, 30.0, 30.0, 6.0, 3.0, C_GOLD_HI)
	_corner_rect(origin, sx, sy, 30.0, 30.0, 3.0, 6.0, C_GOLD_HI)
	_corner_rect(origin, sx, sy, 41.0, 27.0, 2.0, 2.0, C_BRASS_DARK)
	_corner_rect(origin, sx, sy, 27.0, 41.0, 2.0, 2.0, C_BRASS_DARK)
	# 角部铆钉与宝石
	_corner_rect(origin, sx, sy, 47.0, 13.0, 2.0, 2.0, C_GOLD_HI)
	_corner_rect(origin, sx, sy, 13.0, 47.0, 2.0, 2.0, C_GOLD_HI)
	var gem_at := Vector2(origin.x + sx * 17.0, origin.y + sy * 17.0)
	_draw_gem(gem_at, 3.0, 0.9)


func _draw_panel_gems(rect: Rect2) -> void:
	# 上/下/左/右中点的青蓝宝石（与战斗 HUD 表盘宝石同源）
	_draw_gem(Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + 2.0), 6.0, 1.0)
	_draw_gem(Vector2(rect.position.x + rect.size.x * 0.5, rect.end.y - 2.0), 5.0, 0.9)
	_draw_gem(Vector2(rect.position.x + 1.0, rect.position.y + rect.size.y * 0.5), 6.0, 0.95)
	_draw_gem(Vector2(rect.end.x - 1.0, rect.position.y + rect.size.y * 0.5), 6.0, 0.95)
	# 左右侧黄铜扣
	var cy := rect.position.y + rect.size.y * 0.5
	var clasp_xs: Array[float] = [rect.position.x - 4.0, rect.end.x - 6.0]
	for x in clasp_xs:
		draw_rect(Rect2(x, cy - 24.0, 10.0, 48.0), Color("2e2010"))
		draw_rect(Rect2(x + 1.0, cy - 22.0, 8.0, 44.0), C_BRASS)
		draw_rect(Rect2(x + 2.0, cy - 20.0, 2.0, 40.0), C_GOLD_HI)
		draw_rect(Rect2(x + 5.0, cy - 12.0, 2.0, 24.0), C_BRASS_DARK)


func _draw_header_ornament(cx: float, y: float, half_span: float, inner: float) -> void:
	var sides: Array[float] = [-1.0, 1.0]
	for side in sides:
		var a := cx + side * inner
		var b := cx + side * half_span
		var x0 := minf(a, b)
		var x1 := maxf(a, b)
		draw_line(Vector2(x0, y - 1.0), Vector2(x1, y - 1.0), C_GOLD_HI, 1.0)
		draw_line(Vector2(x0, y), Vector2(x1, y), C_BRASS_LIGHT, 2.0)
		draw_line(Vector2(x0, y + 2.0), Vector2(x1, y + 2.0), C_BRASS_DARK, 1.0)
		# 末端羽翼
		var dir := signf(side)
		var tip_a := b
		var tip_b := tip_a + dir * 8.0
		draw_rect(Rect2(minf(tip_a, tip_b), y - 4.0, 8.0, 8.0), C_BRASS_MID)
		draw_rect(Rect2(minf(tip_a, tip_b), y - 4.0, 8.0, 1.0), C_GOLD_HI)
		var tip_c := tip_b + dir * 7.0
		draw_rect(Rect2(minf(tip_b, tip_c), y - 2.0, 7.0, 4.0), C_BRASS_LIGHT)
		draw_rect(Rect2(minf(tip_c, tip_c + dir * 5.5), y - 1.0, 6.0, 2.0), C_BRASS_MID)
		var gem_at := Vector2(cx + side * inner, y)
		_draw_gem(gem_at, 4.0, 1.0)
		draw_rect(Rect2(minf(gem_at.x, gem_at.x + dir * 18.0), y - 1.0, 18.0, 2.0),
				C_BRASS_LIGHT)


func _draw_frame_edges(rect: Rect2, cut: float, light: Color, dark: Color) -> void:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	# 左上受光
	draw_line(Vector2(x0, y0 + cut), Vector2(x0 + cut, y0), light, 1.0)
	draw_line(Vector2(x0 + cut, y0), Vector2(x1 - cut, y0), light, 1.0)
	draw_line(Vector2(x1 - cut, y0), Vector2(x1, y0 + cut), light, 1.0)
	# 右下暗部
	draw_line(Vector2(x1, y1 - cut), Vector2(x1 - cut, y1), dark, 1.0)
	draw_line(Vector2(x1 - cut, y1), Vector2(x0 + cut, y1), dark, 1.0)
	draw_line(Vector2(x0 + cut, y1), Vector2(x0, y1 - cut), dark, 1.0)


func _draw_soft_corners(rect: Rect2, length: float, color: Color) -> void:
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	draw_line(Vector2(x0, y0 + length), Vector2(x0, y0), color, 1.0)
	draw_line(Vector2(x0, y0), Vector2(x0 + length, y0), color, 1.0)
	draw_line(Vector2(x1 - length, y0), Vector2(x1, y0), color, 1.0)
	draw_line(Vector2(x1, y0), Vector2(x1, y0 + length), color, 1.0)
	draw_line(Vector2(x0, y1 - length), Vector2(x0, y1), color, 1.0)
	draw_line(Vector2(x0, y1), Vector2(x0 + length, y1), color, 1.0)
	draw_line(Vector2(x1, y1), Vector2(x1, y1 - length), color, 1.0)
	draw_line(Vector2(x1, y1), Vector2(x1 - length, y1), color, 1.0)


# ── 基础绘制工具 ───────────────────────────────────────────────────────


func _chamfer(rect: Rect2, cut: float) -> PackedVector2Array:
	var c := minf(cut, minf(rect.size.x, rect.size.y) * 0.5)
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	return PackedVector2Array([
		Vector2(x0 + c, y0), Vector2(x1 - c, y0), Vector2(x1, y0 + c),
		Vector2(x1, y1 - c), Vector2(x1 - c, y1), Vector2(x0 + c, y1),
		Vector2(x0, y1 - c), Vector2(x0, y0 + c),
	])


func _fill_chamfer(rect: Rect2, cut: float, color: Color) -> void:
	draw_colored_polygon(_chamfer(rect, cut), color)


func _stroke_chamfer(rect: Rect2, cut: float, color: Color, width: float) -> void:
	var pts := _chamfer(rect, cut)
	pts.append(pts[0])
	draw_polyline(pts, color, width)


func _circle_points(c: Vector2, r: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segments + 1:
		var ang := TAU * float(i % segments) / float(segments)
		pts.append(c + Vector2(cos(ang), sin(ang)) * r)
	return pts


func _arc_point(c: Vector2, r: float, ang: float, sx: float, sy: float) -> Vector2:
	return c + Vector2(cos(ang) * sx, sin(ang) * sy) * r


func _arc_points(c: Vector2, r: float, a0: float, a1: float, segments: int,
		sx: float, sy: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segments + 1:
		var ang := lerpf(a0, a1, float(i) / float(segments))
		pts.append(_arc_point(c, r, ang, sx, sy))
	return pts


func _draw_gem(c: Vector2, r: float, bright: float = 1.0) -> void:
	var rr := r + 2.0
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0.0, -rr), c + Vector2(rr, 0.0),
		c + Vector2(0.0, rr), c + Vector2(-rr, 0.0),
	]), Color("08111f"))
	var rg := r + 1.0
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0.0, -rg), c + Vector2(rg, 0.0),
		c + Vector2(0.0, rg), c + Vector2(-rg, 0.0),
	]), C_BRASS_LIGHT)
	var top := c + Vector2(0.0, -r)
	var right := c + Vector2(r, 0.0)
	var bottom := c + Vector2(0.0, r)
	var left := c + Vector2(-r, 0.0)
	var mid := c + Vector2(0.0, -r * 0.12)
	draw_colored_polygon(PackedVector2Array([top, left, mid]),
			Color(0.85, 0.99, 1.0, bright))
	draw_colored_polygon(PackedVector2Array([top, mid, right]),
			Color(0.37, 0.86, 0.92, bright))
	draw_colored_polygon(PackedVector2Array([left, bottom, mid]),
			Color(0.12, 0.58, 0.69, bright))
	draw_colored_polygon(PackedVector2Array([mid, bottom, right]),
			Color(0.07, 0.42, 0.53, bright))
	var hi := maxf(1.0, floorf(r * 0.28))
	draw_rect(Rect2(floorf(c.x - hi), floorf(c.y - r * 0.55), hi, hi),
			Color(1.0, 1.0, 1.0, 0.85 * bright))
	var outline := PackedVector2Array([top, right, bottom, left, top])
	draw_polyline(outline, Color(0.03, 0.13, 0.20, 0.95), 1.0)


func _draw_small_diamond(c: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0.0, -r), c + Vector2(r, 0.0),
		c + Vector2(0.0, r), c + Vector2(-r, 0.0),
	]), color)


func _corner_rect(origin: Vector2, sx: float, sy: float,
		x: float, y: float, w: float, h: float, color: Color) -> void:
	var rx := origin.x + (x if sx > 0.0 else -(x + w))
	var ry := origin.y + (y if sy > 0.0 else -(y + h))
	draw_rect(Rect2(rx, ry, w, h), color)
