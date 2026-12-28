extends Node
## 随机森林地图生成器的契约：形状、确定性、出生点/终点、路线曲折度、路宽、河与桥。
##
## 只测生成器的公开结果（mask / cells / spawn / goal / route / bounds），不碰内部实现。
## 这个套件是纯数据 + 纯函数，跑得飞快（不需要真关卡）。

const GEN := preload("res://scripts/world/forest_map.gd")
const SIZE := Vector2i(288, 168)
const SEED := 20261202

var _fails := 0


func _ready() -> void:
	var m: RefCounted = GEN.new()
	m.generate(SIZE, SEED)

	var again: RefCounted = GEN.new()
	again.generate(SIZE, SEED)

	# 1) 确定性
	_check(hash(m.mask.get_data()) == hash(again.mask.get_data()),
			"同一个种子生成同一张遮罩")
	_check(m.spawn.is_equal_approx(again.spawn) and m.goal.is_equal_approx(again.goal),
			"同一个种子出生点/终点也一样")
	var other: RefCounted = GEN.new()
	other.generate(SIZE, SEED + 1)
	_check(hash(m.mask.get_data()) != hash(other.mask.get_data()),
			"换一个种子就换一张地图")

	# 2) 出生点/终点分居两侧
	_check(m.spawn.x < -SIZE.x * 0.25 and m.goal.x > SIZE.x * 0.25,
			"出生点在左边、终点在右边（%.0f / %.0f）" % [m.spawn.x, m.goal.x])
	_check(absf(m.goal.x - m.spawn.x) > SIZE.x * 0.6,
			"两点横跨地图（相距 %.0f，地图宽 %d）" % [absf(m.goal.x - m.spawn.x), SIZE.x])
	_check(m.is_passable(m.spawn) and m.is_passable(m.goal),
			"出生点和终点都站在能站的地方")

	# 3) 路线：x 单调、足够曲折
	var monotonic := true
	var z_min := 9999.0
	var z_max := -9999.0
	for i in m.route.size():
		var p: Vector2 = m.route[i]
		z_min = minf(z_min, p.y)
		z_max = maxf(z_max, p.y)
		if i > 0 and p.x <= m.route[i - 1].x:
			monotonic = false
	_check(monotonic, "路线从出生点一路向右（x 单调）")
	_check(z_max - z_min > SIZE.y * 0.3,
			"路线够曲折（上下摆幅 %.0f，地图高 %d）" % [z_max - z_min, SIZE.y])

	# 4) 路面宽度：在路线中段的几个 x 上横向量
	var widths: Array[float] = []
	for frac in [0.3, 0.5, 0.7]:
		var wx: float = lerpf(-SIZE.x * 0.5 + 8.0, SIZE.x * 0.5 - 8.0, frac)
		var zr: float = m.route_z(wx)
		var half := 0.0
		while half < 40.0:
			var k: int = m.kind_at_world(Vector3(wx, 0.0, zr + half + 1.0))
			# 桥也算路面的一部分（路从桥上过）
			if k != GEN.Kind.PATH and k != GEN.Kind.BRIDGE:
				break
			half += 1.0
		widths.append(half * 2.0)
	var min_w: float = widths.min()
	_check(min_w >= GEN.ROUTE_HALF * 2.0 * 0.8,
			"路面够宽（最窄 %.0f 米，目标 ~%.0f）" % [min_w, GEN.ROUTE_HALF * 2.0])

	# 5) 林地跟着路走：路边是林地，远离路线就是区域外
	var follows := true
	for frac in [0.2, 0.45, 0.65, 0.85]:
		var wx: float = lerpf(-SIZE.x * 0.5 + 8.0, SIZE.x * 0.5 - 8.0, frac)
		var zr: float = m.route_z(wx)
		if m.kind_at_world(Vector3(wx, 0.0, zr)) != GEN.Kind.PATH:
			follows = false
		var far: float = m.band_half(wx) + 24.0
		if m.kind_at_world(Vector3(wx, 0.0, zr + far)) != GEN.Kind.OUTSIDE:
			follows = false
	_check(follows, "林地贴着路线长，路线外一段就是区域外")

	# 6) 河与桥
	_check(m.river_x0 < m.river_x1, "有河（x 区间 %.0f~%.0f）" % [m.river_x0, m.river_x1])
	_check(m.river_x0 > -SIZE.x * 0.5 and m.river_x1 < SIZE.x * 0.5, "河在地图中间段")
	_check(m.bridges.size() == 1, "架了一座桥（实际 %d）" % m.bridges.size())
	if m.bridges.size() == 1:
		var z: float = m.bridges[0]
		_check(absf(z - m.route_z((m.river_x0 + m.river_x1) * 0.5)) < 6.0,
				"桥架在路线过河的位置（桥 z=%.1f）" % z)
	var bridge_cells := 0
	var water_cells := 0
	for cy in m.rows:
		for cx in m.cols:
			match m.cell_kind(cx, cy):
				GEN.Kind.BRIDGE:
					bridge_cells += 1
				GEN.Kind.WATER:
					water_cells += 1
	_check(bridge_cells >= 4, "桥面有格子（%d 格）" % bridge_cells)
	_check(water_cells >= 20, "河面有格子（%d 格）" % water_cells)

	# 7) 刷怪安全性：水中心不能刷，能刷的地方一定能站
	var water_pos: Variant = _find_kind(m, GEN.Kind.WATER)
	_check(water_pos != null and not m.is_walkable(water_pos), "河里不能刷怪")
	var bad := 0
	var walked := 0
	for i in 300:
		var p := Vector3(randf_range(-SIZE.x * 0.5, SIZE.x * 0.5), 0.0,
				randf_range(-SIZE.y * 0.5, SIZE.y * 0.5))
		if not m.is_walkable(p):
			continue
		walked += 1
		if not m.is_passable(p):
			bad += 1
	_check(walked > 50 and bad == 0, "能刷怪的点都能站（抽查 %d 个）" % walked)

	# 8) 竞技场/宝箱/树
	var hall_ok := 0
	for h in m.halls:
		if m.is_passable(h):
			hall_ok += 1
	_check(m.halls.size() == 4 and hall_ok == 4, "四座殿堂都落在能站的地方")
	var guardian_ok := 0
	var min_gap := 999.0
	for i in m.guardians.size():
		var g: Vector3 = m.guardians[i]
		if m.is_passable(g):
			guardian_ok += 1
		if i > 0:
			min_gap = minf(min_gap, g.distance_to(m.guardians[i - 1]))
	_check(m.guardians.size() == 4 and guardian_ok == 4,
			"四座护法祭坛都压在能站的路面上（%d/4）" % guardian_ok)
	_check(min_gap > 30.0, "四座祭坛彼此隔开（最近 %.0f 米）" % min_gap)
	_check(m.is_passable(m.hidden), "隐藏宝箱落在能站的地方")
	var tree_out := 0
	for t in m.tree_spots:
		var pos: Vector3 = t["pos"]
		# 树允许长在林带上，也允许长在紧贴林带的外圈（树墙）；离可站格 > 6 米才算跑飞
		if m.kind_at_world(pos) == GEN.Kind.OUTSIDE and not _near_walkable(m, pos, 6.0):
			tree_out += 1
	_check(tree_out == 0, "树都在林地或紧贴林地边缘（跑出去 %d 棵）" % tree_out)

	# 9) 地图尺寸与包围盒
	_check(m.inside_bounds.size.x > 240.0 and m.inside_bounds.size.y > 110.0,
			"地图比旧版大（%.0f×%.0f）" % [m.inside_bounds.size.x, m.inside_bounds.size.y])
	_check(m.quad.size.x > SIZE.x + 40.0, "地面比地图大一圈，留了看不见边缘的余量")

	# 殿堂 / 祭坛 / 宝箱：整块占地都必须落在陆地上（2026-12-09 用户截图：殿堂泡进河里）
	var wet := 0
	var on_bridge := 0
	for i in range(13):
		var fm: RefCounted = GEN.new()
		fm.generate(SIZE, 5000 + i if i < 12 else 20261202)
		for spot in fm.spirits + fm.halls + [fm.hidden]:
			if fm.kind_at_world(spot) == GEN.Kind.BRIDGE:
				on_bridge += 1
		for h in fm.halls:
			if not fm._fits(h, 4.6, 3.6):
				wet += 1
		for sp in fm.spirits:
			if not fm._fits(sp, 1.8, 1.8):
				wet += 1
		if not fm._fits(fm.hidden, 1.6, 1.6):
			wet += 1
	_check(wet == 0, "13 张图的殿堂/祭坛/宝箱都不泡在水里（越界 %d 处）" % wet)

	_check(on_bridge == 0, "桥面没有殿堂、元素祭坛或宝箱")
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()


func _find_kind(m: RefCounted, kind: int) -> Variant:
	for cy in m.rows:
		for cx in m.cols:
			if m.cell_kind(cx, cy) == kind:
				return m.cell_center(cx, cy)
	return null


func _near_walkable(m: RefCounted, p: Vector3, dist: float) -> bool:
	var r := int(ceil(dist / GEN.CELL))
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var q := p + Vector3(dx * GEN.CELL, 0.0, dz * GEN.CELL)
			if m.is_passable(q):
				return true
	return false


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
