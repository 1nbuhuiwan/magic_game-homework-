extends RefCounted
## 随机森林地图生成器（纯数据，不碰场景节点）。
##
## 形状规则（对应 2026-12-02 用户的草图 + 反馈）：
##   · 先定一条**反复摆动的路线**（黄色）：从左到右贯穿，横向振幅做到高度的 ±35%；
##   · 林地（绿色）是**沿着路线长出来的一条带子**：中心线就是路线，宽度沿路随机变化，
##     所以森林的走势和路一样，不是一个大圆；
##   · 路面本身很宽（默认 22 米），走起来像一条林间大道，而不是小径；
##   · 出生点在左边、终点在右边（框的两侧），河里在中段横切一次、上面架一座桥；
##   · 框外是留白 + 外圈树墙 + 压暗的地面，走到空气墙边看不到地图边缘。
##
## 确定性：同一个 seed → 完全一样的地图（测试会校验）。种子存在 GameState.map_seed。

const CELL := 2.0
const MASK_PX_PER_CELL := 4  # 遮罩分辨率：0.5 世界单位一个像素

enum Kind { OUTSIDE, FOREST, PATH, WATER, BRIDGE }

## 遮罩里的标记色（着色器按这些颜色分辨地形，见 forest_ground.gdshader）
const COLOR_FOREST := Color(0.0, 1.0, 0.0)
const COLOR_PATH := Color(1.0, 1.0, 1.0)
const COLOR_WATER := Color(0.0, 0.0, 1.0)
const COLOR_BRIDGE := Color(1.0, 0.0, 1.0)
const COLOR_OUTSIDE := Color(0.0, 0.0, 0.0)

## 理论框（黑框）默认尺寸：比旧地图（200×96）大不少。
const DEFAULT_SIZE := Vector2i(288, 168)
## 框外留白：地面四边形比理论框大这么多，避免在空气墙边看到地面边缘。
const DEFAULT_MARGIN := 48.0

## 路面半宽（米）。用户要求"宽 3~5 倍"：原来是 5 米宽，这里 22 米左右。
const ROUTE_HALF := 11.0
## 林地比路面再宽出来的部分（沿路随机变化）
const BAND_EXTRA_MIN := 13.0
const BAND_EXTRA_MAX := 30.0

var size := DEFAULT_SIZE
var margin := DEFAULT_MARGIN
var cols := 0
var rows := 0
var cells := PackedByteArray()
var mask: Image
var rng := RandomNumberGenerator.new()
var rng_seed := 0

var spawn := Vector3.ZERO
var goal := Vector3.ZERO
## 路线经过的格子（从出生点到终点，按 x 单调）
var path: Array[Vector2i] = []
## 路线中心线（世界坐标），画遮罩/文档看"黄线"用
var route := PackedVector2Array()
var inside_bounds := Rect2()
var quad := Rect2()

var river_x0 := 0.0
var river_x1 := 0.0
var bridges: Array[float] = []
var bridge_depth := 26.0

var halls: Array[Vector3] = []
var guardians: Array[Vector3] = []
## 元素微精灵祭坛（给 Mage.acquire 的加护，和给自然力量的殿堂分开）
var spirits: Array[Vector3] = []
var hidden := Vector3.ZERO
var tree_spots: Array[Dictionary] = []

## 路线：三层正弦 + 相位，保证"曲折"且平滑
var _amp := Vector3.ZERO
var _freq := Vector3.ZERO
var _phase := Vector3.ZERO


func generate(p_size: Vector2i = DEFAULT_SIZE, p_seed: int = 1,
		p_margin: float = DEFAULT_MARGIN) -> void:
	size = p_size
	margin = p_margin
	rng_seed = p_seed
	rng.seed = p_seed
	cols = int(size.x / CELL)
	rows = int(size.y / CELL)
	cells.resize(cols * rows)
	cells.fill(Kind.OUTSIDE)
	tree_spots.clear()
	halls.clear()
	guardians.clear()
	spirits.clear()
	bridges.clear()
	path.clear()
	route.clear()

	_plan_route()
	_carve_band()
	_carve_river()
	_pick_spawn_and_goal()
	_place_landmarks()
	compute_bounds()
	_plant_trees()
	quad = Rect2(Vector2(-size) * 0.5 - Vector2(margin, margin),
			Vector2(size) + Vector2(margin, margin) * 2.0)
	_build_mask()


# ── 路线 ────────────────────────────────────────────────────────────────


## 三层正弦叠加：1.4 / 2.8 / 5.2 个周期，振幅加起来约 ±0.35 个地图高。
func _plan_route() -> void:
	var h := float(size.y)
	_amp = Vector3(h * 0.13, h * 0.065, h * 0.030)
	_freq = Vector3(TAU * 1.4 / float(size.x), TAU * 2.8 / float(size.x), TAU * 5.2 / float(size.x))
	_phase = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
	# 采样成折线（给遮罩/文档/殿堂定位用）
	route.clear()
	var x0 := -size.x * 0.5 + CELL * 2.0
	var x1 := size.x * 0.5 - CELL * 2.0
	var n := 96
	for i in n + 1:
		var x: float = lerpf(x0, x1, float(i) / float(n))
		route.append(Vector2(x, route_z(x)))


## 路中心线在某个 x 处的 z（世界坐标）。
func route_z(wx: float) -> float:
	return _amp.x * sin(_freq.x * wx + _phase.x) \
			+ _amp.y * sin(_freq.y * wx + _phase.y) \
			+ _amp.z * sin(_freq.z * wx + _phase.z)


## 林地半宽：路面 + 沿路变化的余量（随机起伏，边缘更不规则）。
func band_half(wx: float) -> float:
	var extra := lerpf(BAND_EXTRA_MIN, BAND_EXTRA_MAX,
			0.5 + 0.5 * sin(wx * 0.055 + _phase.y))
	extra += 5.0 * sin(wx * 0.16 + _phase.z)
	# 两端收口：地图的头尾收成路面宽度，不会是一刀切平的截面
	var br := _band_range()
	var t := clampf(minf(wx - br.x, br.y - wx) / 16.0, 0.0, 1.0)
	return ROUTE_HALF + maxf(6.0, extra) * t


## x 处的路线斜率（用来算"到中心线的垂直距离"，否则陡的地方路会变窄）。
func _slope(wx: float) -> float:
	return _amp.x * _freq.x * cos(_freq.x * wx + _phase.x) \
			+ _amp.y * _freq.y * cos(_freq.y * wx + _phase.y) \
			+ _amp.z * _freq.z * cos(_freq.z * wx + _phase.z)


func _band_range() -> Vector2:
	return Vector2(-size.x * 0.5 + CELL * 2.0, size.x * 0.5 - CELL * 2.0)


## 标记林地与路面：按"到中心线的垂直距离"判断，带子自然跟着路拐。
func _carve_band() -> void:
	var br := _band_range()
	for cx in cols:
		var wx := _world_x(cx)
		if wx < br.x or wx > br.y:
			continue
		var zr := route_z(wx)
		var slope := _slope(wx)
		var norm := sqrt(1.0 + slope * slope)
		var bh := band_half(wx)
		var rh := ROUTE_HALF
		for cy in rows:
			var d := absf(_world_z(cy) - zr) / norm
			if d <= rh:
				_set_kind(cx, cy, Kind.PATH)
			elif d <= bh:
				_set_kind(cx, cy, Kind.FOREST)


func _carve_river() -> void:
	var br := _band_range()
	# 河放在地图中段，竖着切一刀；桥就架在路线过河的地方
	var frac: float = rng.randf_range(0.45, 0.58)
	var mid_x: float = lerpf(br.x, br.y, frac)
	var half_w: float = rng.randf_range(7.0, 10.0)
	river_x0 = mid_x - half_w
	river_x1 = mid_x + half_w
	for cx in cols:
		var wx := _world_x(cx)
		if wx < river_x0 or wx > river_x1:
			continue
		for cy in rows:
			# ⚠️ 路面也要淹：只淹 FOREST 的话，主路会变成"水上旱路"——
			# 遮罩看是水、格子却是 PATH，玩家能踩着水面走过去（审查 M17）。
			if _kind(cx, cy) == Kind.FOREST or _kind(cx, cy) == Kind.PATH:
				_set_kind(cx, cy, Kind.WATER)

	# 桥：路线与河的交叉点
	var z := route_z(mid_x)
	bridges.append(z)
	var depth_cells: int = int(round(bridge_depth / CELL))
	var cx0 := _cell_x(river_x0)
	var cx1 := _cell_x(river_x1)
	var cy_c := _cell_z(z)
	for cy in range(cy_c - depth_cells / 2, cy_c + depth_cells / 2 + 1):
		for cx in range(cx0, cx1 + 1):
			if _kind(cx, cy) == Kind.WATER or _kind(cx, cy) == Kind.PATH:
				_set_kind(cx, cy, Kind.BRIDGE)


func _pick_spawn_and_goal() -> void:
	var br := _band_range()
	var spawn_x := br.x + CELL * 2.0
	var goal_x := br.y - CELL * 2.0
	spawn = Vector3(spawn_x, 0.0, route_z(spawn_x))
	goal = Vector3(goal_x, 0.0, route_z(goal_x))
	_set_kind(_cell_x(spawn.x), _cell_z(spawn.z), Kind.PATH)
	_set_kind(_cell_x(goal.x), _cell_z(goal.z), Kind.PATH)
	# path 记成"按列取中心"的格子列表（x 单调，路一定连着）
	path.clear()
	var c0 := _cell_x(spawn.x)
	var c1 := _cell_x(goal.x)
	for cx in range(c0, c1 + 1):
		path.append(Vector2i(cx, _cell_z(route_z(_world_x(cx)))))


## 殿堂贴着路边、在林地一侧；护法者在终点前；宝箱塞在林带最宽的地方。
func _place_landmarks() -> void:
	var br := _band_range()
	var fracs := [0.18, 0.38, 0.58, 0.78]
	for i in fracs.size():
		var x: float = lerpf(br.x, br.y, fracs[i])
		var side := 1.0 if (i % 2 == 0) else -1.0
		var off: float = ROUTE_HALF + 6.0 + float(i % 3) * 3.0
		# 殿堂 9×7：整块地都得是陆地，不能一半泡在河里
		halls.append(_roadside_spot(x, off, side, 4.6, 3.6))
	# 元素微精灵祭坛：贴着路边摆，和殿堂（18/38/58/78%）与护法（26/46/66/86%）错开
	for i in 4:
		var sx: float = lerpf(br.x, br.y, 0.10 + float(i) * 0.20)
		var s_side: float = 1.0 if i % 2 == 0 else -1.0
		spirits.append(_roadside_spot(sx, ROUTE_HALF + 4.5, s_side, 1.8, 1.8))

	# 四座护法祭坛：**压在路中间**，屏障才能横着拦住去路；彼此隔开 1/4 张图左右。
	guardians.clear()
	for frac in [0.26, 0.46, 0.66, 0.86]:
		var gx: float = lerpf(br.x, br.y, frac)
		guardians.append(Vector3(gx, 0.0, route_z(gx)))
	hidden = _roadside_spot(br.x + 26.0, ROUTE_HALF + 8.0, -1.0, 1.6, 1.6)


# ── 树林 ────────────────────────────────────────────────────────────────


func _plant_trees() -> void:
	for cy in rows:
		for cx in cols:
			if _kind(cx, cy) != Kind.FOREST:
				continue
			# 3 格一株（约 6 米），整张图约 600~900 棵
			if cx % 3 != 0 or cy % 3 != 0:
				continue
			var p := _center_of(cx, cy)
			var d := absf(p.z - route_z(p.x)) / sqrt(1.0 + pow(_slope(p.x), 2.0))
			var bh := band_half(p.x)
			var edge := clampf((d - ROUTE_HALF) / maxf(1.0, bh - ROUTE_HALF), 0.0, 1.0)
			# 越靠林带边缘越密，形成"树墙"
			var prob := 0.30 + edge * 0.55
			if rng.randf() > prob:
				continue
			_add_tree(p, rng.randf_range(0.8, 1.2))
	# 带子外面紧贴边缘再种一圈，挡住"地图外面"
	for cy in rows:
		for cx in cols:
			if _kind(cx, cy) != Kind.OUTSIDE:
				continue
			if (cx + cy) % 2 != 0:
				continue
			var p2 := _center_of(cx, cy)
			if not _near_inside(p2, 3.5):
				continue
			if rng.randf() > 0.9:
				continue
			_add_tree(p2, rng.randf_range(0.9, 1.25))


func _near_inside(p: Vector3, dist: float) -> bool:
	var c := Vector2i(_cell_x(p.x), _cell_z(p.z))
	var r := int(ceil(dist / CELL))
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if is_inside_cell(c.x + dx, c.y + dy):
				return true
	return false


func _add_tree(p: Vector3, s: float) -> void:
	tree_spots.append({"pos": Vector3(p.x + rng.randf_range(-0.9, 0.9), 0.0,
			p.z + rng.randf_range(-0.9, 0.9)), "scale": s})


# ── 遮罩 ────────────────────────────────────────────────────────────────


## 逐列画：整列先铺黑（区域外），再铺林地、路面、河、桥。
## 列内的上下边界跟着路线移动，所以边缘是顺滑的曲线，不是一格一格的台阶。
func _build_mask() -> void:
	var px := MASK_PX_PER_CELL
	var mw := int(round(quad.size.x / CELL * float(px)))
	var mh := int(round(quad.size.y / CELL * float(px)))
	mask = Image.create(mw, mh, false, Image.FORMAT_RGB8)
	mask.fill(COLOR_OUTSIDE)
	var step := quad.size.x / float(mw)
	var br := _band_range()

	for x in mw:
		var wx := quad.position.x + (float(x) + 0.5) * step
		if wx < br.x or wx > br.y:
			continue
		var zr := route_z(wx)
		var slope := _slope(wx)
		var norm := sqrt(1.0 + slope * slope)
		var bh := band_half(wx) * norm
		# 保留 22 米通行带，只在中央画出踩实的土路。
		var rh := (3.6 + 0.55 * sin(wx * 0.72) + 0.3 * sin(wx * 1.7)) * norm
		var y_band0 := _py_for(zr - bh, step, mh)
		var y_band1 := _py_for(zr + bh, step, mh)
		var y_road0 := _py_for(zr - rh, step, mh)
		var y_road1 := _py_for(zr + rh, step, mh)
		_fill_col(x, y_band0, y_band1, COLOR_FOREST, mh)
		_fill_col(x, y_road0, y_road1, COLOR_PATH, mh)

	# 河：只覆盖林地范围内的部分，再让桥盖住过河点
	var x0 := _px_for(river_x0, step, mw)
	var x1 := _px_for(river_x1, step, mw)
	for x in range(x0, x1 + 1):
		var wx2 := quad.position.x + (float(x) + 0.5) * step
		var zr2 := route_z(wx2)
		var bh2 := band_half(wx2) * sqrt(1.0 + pow(_slope(wx2), 2.0))
		_fill_col(x, _py_for(zr2 - bh2, step, mh), _py_for(zr2 + bh2, step, mh),
				COLOR_WATER, mh)
	for z in bridges:
		var y0 := _py_for(z - bridge_depth * 0.5, step, mh)
		var y1 := _py_for(z + bridge_depth * 0.5, step, mh)
		for x in range(x0, x1 + 1):
			_fill_col(x, y0, y1, COLOR_BRIDGE, mh)


func _fill_col(x: int, y0: int, y1: int, col: Color, mh: int) -> void:
	if y1 <= y0:
		return
	mask.fill_rect(Rect2i(x, clampi(y0, 0, mh - 1), 1, clampi(y1 - y0, 1, mh)), col)


func _py_for(wz: float, step: float, mh: int) -> int:
	return clampi(int(floor((wz - quad.position.y) / step)), 0, mh - 1)


func _px_for(wx: float, step: float, mw: int) -> int:
	return clampi(int(floor((wx - quad.position.x) / step)), 0, mw - 1)


# ── 查询 ────────────────────────────────────────────────────────────────


func kind_at_world(p: Vector3) -> int:
	return _kind(_cell_x(p.x), _cell_z(p.z))


## 这个点本身能不能站人（水/地图外不行）。
func is_passable(p: Vector3) -> bool:
	var k := kind_at_world(p)
	return k == Kind.FOREST or k == Kind.PATH or k == Kind.BRIDGE


## 能不能在这儿刷怪：要能站，并且前后左右一个格子也不能是水/地图外
## （挡墙是按格子生成的，贴边刷出来的怪会卡在墙里）。
## 路边找一块"整块都是陆地"的地方：先按原侧/原偏移，不行就缩偏移、换侧、沿路前后挪。
## 2026-12-09 修：殿堂曾经按固定偏移直接摆，结果整座泡进河里（用户截图）。
func _roadside_spot(x_in: float, off_in: float, side_in: float,
		half_x: float, half_z: float) -> Vector3:
	var br := _band_range()
	for dx in [0.0, -6.0, 6.0, -12.0, 12.0, -20.0, 20.0, -32.0, 32.0]:
		var x: float = clampf(x_in + dx, br.x + 4.0, br.y - 4.0)
		var zr := route_z(x)
		for side in [side_in, -side_in]:
			for off in [off_in, off_in - 4.0, off_in + 4.0, ROUTE_HALF + 2.0]:
				var p := Vector3(x, 0.0, zr + side * maxf(off, 1.0))
				if _fits(p, half_x, half_z):
					return p
	# 沿主路找最近的可用陆地，避免退回河中央的桥面。
	for i in cols:
		for direction in [-1, 1]:
			var x: float = x_in + direction * i * CELL
			if x >= br.x and x <= br.y:
				var p := Vector3(x, 0.0, route_z(x))
				if _fits(p, half_x, half_z):
					return p
	return spawn


## 占地是否全是陆地：中心 + 四角 + 边中点，用 is_walkable 逐个查。
func _fits(p: Vector3, half_x: float, half_z: float) -> bool:
	# 桥可通行，但不放建筑。按河道实际边界为画面预留一格。
	if p.x + half_x >= river_x0 - CELL and p.x - half_x <= river_x1 + CELL:
		return false
	for dx in [-half_x, 0.0, half_x]:
		for dz in [-half_z, 0.0, half_z]:
			if not is_walkable(Vector3(p.x + dx, 0.0, p.z + dz)):
				return false
	return true


func is_walkable(p: Vector3) -> bool:
	for d in [Vector2.ZERO, Vector2(-CELL, 0), Vector2(CELL, 0), Vector2(0, -CELL), Vector2(0, CELL)]:
		var k := kind_at_world(Vector3(p.x + d.x, 0.0, p.z + d.y))
		if k == Kind.WATER or k == Kind.OUTSIDE:
			return false
	return true


func cell_kind(cx: int, cy: int) -> int:
	return _kind(cx, cy)


func cell_center(cx: int, cy: int) -> Vector3:
	return _center_of(cx, cy)


func is_inside_cell(cx: int, cy: int) -> bool:
	return _kind(cx, cy) in [Kind.FOREST, Kind.PATH, Kind.BRIDGE]


# ── 内部 ────────────────────────────────────────────────────────────────


func _set_kind(cx: int, cy: int, k: int) -> void:
	if cx < 0 or cy < 0 or cx >= cols or cy >= rows:
		return
	cells[cy * cols + cx] = k


func _kind(cx: int, cy: int) -> int:
	if cx < 0 or cy < 0 or cx >= cols or cy >= rows:
		return Kind.OUTSIDE
	return cells[cy * cols + cx]


func _center_of(cx: int, cy: int) -> Vector3:
	return Vector3(_world_x(cx), 0.0, _world_z(cy))


func _world_x(cx: int) -> float:
	return -size.x * 0.5 + (float(cx) + 0.5) * CELL


func _world_z(cy: int) -> float:
	return -size.y * 0.5 + (float(cy) + 0.5) * CELL


func _cell_x(wx: float) -> int:
	return clampi(int(floor((wx + size.x * 0.5) / CELL)), 0, cols - 1)


func _cell_z(wz: float) -> int:
	return clampi(int(floor((wz + size.y * 0.5) / CELL)), 0, rows - 1)


func compute_bounds() -> Rect2:
	var min_x := cols
	var min_y := rows
	var max_x := -1
	var max_y := -1
	for cy in rows:
		for cx in cols:
			if not is_inside_cell(cx, cy):
				continue
			min_x = mini(min_x, cx)
			min_y = mini(min_y, cy)
			max_x = maxi(max_x, cx)
			max_y = maxi(max_y, cy)
	if max_x < 0:
		inside_bounds = Rect2(Vector2(-size) * 0.5, Vector2(size))
	else:
		inside_bounds = Rect2(
				Vector2(_world_x(min_x) - CELL * 0.5, _world_z(min_y) - CELL * 0.5),
				Vector2(max_x - min_x + 1, max_y - min_y + 1) * CELL)
	return inside_bounds
