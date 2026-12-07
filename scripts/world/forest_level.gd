extends Node3D
## 森林关卡：**随机生成**的异形地图（规则见 scripts/world/forest_map.gd）。
##
## 生成器负责形状与内容（异形边界、主路线、河与桥、出生点/终点、殿堂/祭坛/宝箱、树位、遮罩），
## 这里只负责"把数据变成场景"：地面、树、空气墙、玩家、敌人、圣殿门。
##
## 两条硬约束（历史踩过）：
##   1. 走人的平面 y ≤ 0.01，河/桥/路都画在地面着色器上，不要摆 3D 薄板；
##   2. 刷怪点必须查生成器（水/地图外不能站），否则怪会卡在挡墙里。

const MAP_GEN := preload("res://scripts/world/forest_map.gd")
const GROUND_SHADER := "res://assets/shaders/forest_ground.gdshader"
const GRASS_TEX := "res://assets/sprites/ground.png"
const DIRT_TEX := "res://assets/sprites/path.png"
const TREE_SCENE := preload("res://scenes/props/tree.tscn")

const HALL_SCRIPT := preload("res://scripts/world/micro_spirit_hall.gd")
const SPIRIT_SCRIPT := preload("res://scripts/world/spirit_shrine.gd")
const GATE_SCRIPT := preload("res://scripts/world/temple_gate.gd")
const GUARDIAN_SCRIPT := preload("res://scripts/world/guardian_shrine.gd")
const HIDDEN_SCRIPT := preload("res://scripts/world/hidden_cache.gd")

## 理论框（黑框）尺寸；实际地图是框里那块异形区域。旧地图是 200×96，这里做大到 288×168。
const MAP_SIZE := Vector2i(288, 168)
## 框外留白：地面四边形比理论框大一圈，走到空气墙边看不到地面边缘。
const MAP_MARGIN := 48.0

const ENEMY_CAP := 28
## 刷怪离主角至少这么远（米），免得怪直接贴脸出现。
const SPAWN_MIN_DISTANCE := 12.0
const START_ENEMIES := 10

@onready var enemies: Node3D = $Enemies

## 生成结果（scripts/world/forest_map.gd 的实例）
var map
var phase: int = 0
var time_left: float = 0.0
var difficulty: float = 0.0
var _spawn_cd: float = 3.0
var _rescue_cd: float = 1.0
## 护法进度：三道神殿，全倒下才开圣殿门（用户 2026-12-05 定的流程）。
var arenas: Array = []
var guardians_cleared: int = 0
var _arena_active: bool = false
var _gate: Node3D = null
## 四处魔法殿堂（ForestPowers 的四个 id）
var halls: Array = []
## 四处元素微精灵祭坛（Mage 的四个元素加护）
var spirits: Array = []


func is_new_forest() -> bool:
	return true


## 这个点能不能刷怪（要能站，且四周没有水/地图外）。
func is_walkable(p: Vector3) -> bool:
	return map != null and map.is_walkable(p)


## 这个点本身能不能站人（不看四周）——"怪有没有站在水里"用这条。
func is_passable(p: Vector3) -> bool:
	return map != null and map.is_passable(p)


## 小地图相机允许活动的矩形：就是异形区域的包围盒（不是理论框）。
func minimap_bounds() -> Rect2:
	if map == null:
		return Rect2(-MAP_SIZE * 0.5, MAP_SIZE)
	return map.inside_bounds


func _ready() -> void:
	add_to_group("level")
	if GameState.map_seed == 0:
		GameState.map_seed = randi_range(1, 999_999)
	map = MAP_GEN.new()
	map.generate(MAP_SIZE, GameState.map_seed, MAP_MARGIN)

	_hide_old_props()
	_build_ground()
	_build_forest_trees()
	_build_ground_collision()
	_build_air_walls()
	_build_spawn_ring()
	_place_player()
	_build_halls()
	_build_spirits()
	_build_guardians()
	_build_hidden_cache()
	_build_temple_gate()
	ForestPowers.power_granted.connect(func(_id: String) -> void: _try_open_temple_gate())
	_spawn_enemies()


func _process(delta: float) -> void:
	_rescue_cd -= delta
	if _rescue_cd <= 0.0:
		_rescue_cd = 1.0
		_rescue_stuck_enemies()
	# 护法战期间不刷小怪：这是"守关"，不是割草时间。
	if _arena_active:
		return
	_spawn_cd -= delta
	if _spawn_cd > 0.0:
		return
	if enemies.get_child_count() >= ENEMY_CAP:
		_spawn_cd = 2.0
		return
	for i in 2:
		_spawn_one()
	_spawn_cd = 3.0


## 兜底：万一有怪还是站在水里（存档、别的生成路径），捞回岸上。
func _rescue_stuck_enemies() -> void:
	for e in enemies.get_children():
		if e is Node3D and map.kind_at_world((e as Node3D).position) == MAP_GEN.Kind.WATER:
			(e as Node3D).position = _pick_spawn_point()


## 旧森林是手摆的美术（固定河道的水面/反光/岸、草丛、石头），随机地图下全部藏掉。
func _hide_old_props() -> void:
	var parent := get_parent()
	for node_name in ["Ground", "Props"]:
		var n := parent.get_node_or_null(node_name) as Node3D
		if n != null:
			n.visible = false


## 地面：一整块四边形（含留白），着色器按生成的遮罩画草/路/水/桥/林外阴影。
func _build_ground() -> void:
	var quad: Rect2 = map.quad
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts := [
		Vector3(quad.position.x, 0.01, quad.position.y), Vector2(0, 0),
		Vector3(quad.end.x, 0.01, quad.position.y), Vector2(1, 0),
		Vector3(quad.end.x, 0.01, quad.end.y), Vector2(1, 1),
		Vector3(quad.position.x, 0.01, quad.end.y), Vector2(0, 1),
	]
	for idx in [0, 1, 2, 0, 2, 3]:
		var v: Vector3 = verts[idx * 2]
		var uv: Vector2 = verts[idx * 2 + 1]
		st.set_normal(Vector3.UP)
		st.set_uv(uv)
		st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load(GROUND_SHADER)
	mat.set_shader_parameter("map_mask", ImageTexture.create_from_image(map.mask))
	mat.set_shader_parameter("grass_tex", load(GRASS_TEX))
	mat.set_shader_parameter("dirt_tex", load(DIRT_TEX))
	mi.material_override = mat
	add_child(mi)


## 树：生成器给位置与缩放（边界两圈更密，形成"树墙"）。
func _build_forest_trees() -> void:
	for spot in map.tree_spots:
		var tree: Node3D = TREE_SCENE.instantiate() as Node3D
		# 森林树只做视觉；碰撞全部交给空气墙，避免卡在树干。
		if tree is StaticBody3D:
			(tree as StaticBody3D).collision_layer = 0
			(tree as StaticBody3D).collision_mask = 0
		tree.position = spot["pos"]
		var s: float = spot["scale"]
		tree.scale = Vector3(s, s, s)
		add_child(tree)


func _build_ground_collision() -> void:
	var quad: Rect2 = map.quad
	var body := StaticBody3D.new()
	body.name = "MapGroundCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(quad.size.x, 0.5, quad.size.y)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(quad.get_center().x, -0.25, quad.get_center().y)
	add_child(body)


## 空气墙：沿异形边界一格一格铺（水也是墙，桥除外）。
## 玩家撞到的就是地图边缘，但看到的是树墙 + 雾，不是地面边界。
func _build_air_walls() -> void:
	var cell: float = MAP_GEN.CELL
	var origin := Vector2(-MAP_SIZE) * 0.5
	for cy in map.rows:
		var run := -1
		for cx in range(0, map.cols + 1):
			var blocked: bool = cx < map.cols and not _cell_passable(cx, cy)
			if blocked and run < 0:
				run = cx
			elif not blocked and run >= 0:
				_add_wall_run(run, cx - run, cy, cell, origin)
				run = -1


func _cell_passable(cx: int, cy: int) -> bool:
	var k: int = map.cell_kind(cx, cy)
	return k == MAP_GEN.Kind.FOREST or k == MAP_GEN.Kind.PATH or k == MAP_GEN.Kind.BRIDGE


func _add_wall_run(start: int, length: int, row: int, cell: float, origin: Vector2) -> void:
	if length <= 0:
		return
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(float(length) * cell, 8.0, cell)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(
			origin.x + (float(start) + float(length) * 0.5) * cell,
			4.0,
			origin.y + (float(row) + 0.5) * cell)
	add_child(body)


func _build_spawn_ring() -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.2
	tm.outer_radius = 1.7
	tm.rings = 24
	tm.ring_segments = 12
	ring.mesh = tm
	ring.position = map.spawn + Vector3(0, 0.08, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.45, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.4, 0.9)
	mat.emission_energy_multiplier = 0.8
	ring.material_override = mat
	add_child(ring)


func _place_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		player.global_position = map.spawn


## 四处魔法殿堂：树 / 河 / 动物 / 秘法（顺序固定，位置由生成器给）。
const HALL_POWERS := ["tree", "river", "beast", "arcane"]


func _build_halls() -> void:
	halls.clear()
	for i in mini(map.halls.size(), HALL_POWERS.size()):
		var hall := Area3D.new()
		hall.set_script(HALL_SCRIPT)
		hall.set("power_id", HALL_POWERS[i])
		hall.position = map.halls[i]
		add_child(hall)
		halls.append(hall)


## 沿途三道护法祭坛。屏障宽度按该处的林带宽度算，保证整条路都被拦住。
## 四位护法（对应 docs/art/guardians/ 的四份标准）
const GUARDIAN_KINDS := ["tree", "archmage", "soul", "undying"]
const GUARDIAN_NAMES := ["树木护法", "高阶魔法护法", "灵魂护法", "不死护法"]
const GUARDIAN_ELEMENTS := [Elements.Kind.WIND, Elements.Kind.NONE, Elements.Kind.ICE, Elements.Kind.NONE]
const GUARDIAN_HEALTH := [320.0, 380.0, 420.0, 520.0]


## 元素微精灵祭坛：四个元素各一座（Mage.acquire 的加护）。
func _build_spirits() -> void:
	spirits.clear()
	for i in mini(map.spirits.size(), Mage.all.size()):
		var shrine := Area3D.new()
		shrine.set_script(SPIRIT_SCRIPT)
		shrine.set("element_index", i)
		shrine.position = map.spirits[i]
		add_child(shrine)
		spirits.append(shrine)


func _build_guardians() -> void:
	arenas.clear()
	for i in map.guardians.size():
		var pos: Vector3 = map.guardians[i]
		var arena := Area3D.new()
		arena.set_script(GUARDIAN_SCRIPT)
		arena.set("index", i)
		arena.set("guardian_name", GUARDIAN_NAMES[i % GUARDIAN_NAMES.size()])
		arena.set("guardian_kind", GUARDIAN_KINDS[i % GUARDIAN_KINDS.size()])
		arena.set("element", GUARDIAN_ELEMENTS[i % GUARDIAN_ELEMENTS.size()])
		arena.set("max_health", GUARDIAN_HEALTH[i % GUARDIAN_HEALTH.size()])
		arena.set("barrier_half", map.band_half(pos.x) + 10.0)
		arena.position = pos
		arena.started.connect(_on_arena_started)
		arena.cleared.connect(_on_arena_cleared)
		add_child(arena)
		arenas.append(arena)


## 护法现身：小怪"退到视线之外再消失"，然后停止刷怪。
func _on_arena_started(index: int) -> void:
	_arena_active = true
	for e in enemies.get_children():
		if e.has_method("retreat"):
			e.retreat()
	print("[护法] 第 %d 位现身，小怪退场" % (index + 1))


## 护法倒下：这一关放行；三位都倒下 → 开圣殿门。
func _on_arena_cleared(index: int) -> void:
	_arena_active = false
	guardians_cleared += 1
	print("[护法] 第 %d 位倒下（%d/%d）" % [index + 1, guardians_cleared, arenas.size()])
	_try_open_temple_gate()


## 开门条件：四位护法全部倒下 + 四种自然力量全部拿到（原文：集齐四力才能进圣殿）。
func _try_open_temple_gate() -> void:
	if guardians_cleared < arenas.size():
		return
	if not ForestPowers.all_collected():
		print("[圣殿] 护法已清，但还差 %d 种自然力量" % (4 - ForestPowers.count()))
		return
	_open_temple_gate()
	EventBus.camera_shake_requested.emit(0.4, 0.5)


func _open_temple_gate() -> void:
	if _gate != null and _gate.has_method("unlock"):
		_gate.unlock()
		print("[护法] 三道全清，圣殿门开了")


## HUD 问这个拿"当前护法"（名字/血条）。
func current_guardian() -> Node3D:
	for a in arenas:
		if a != null and is_instance_valid(a):
			var g: Node3D = a.get("guardian")
			if g != null and is_instance_valid(g) and not g.is_dead():
				return g
	return null


## 圣殿门交互前的状态：还剩几位护法 / 还差几种力量。
func guardians_left() -> int:
	return maxi(0, arenas.size() - guardians_cleared)


func powers_left() -> int:
	return maxi(0, 4 - ForestPowers.count())


func _build_hidden_cache() -> void:
	var cache := Area3D.new()
	cache.set_script(HIDDEN_SCRIPT)
	cache.position = map.hidden
	add_child(cache)


func _build_temple_gate() -> void:
	var gate := Area3D.new()
	gate.name = "TempleGate"
	gate.set_script(GATE_SCRIPT)
	gate.set("source_dimension", "forest")
	gate.position = map.goal
	add_child(gate)
	_gate = gate


# ── 刷怪 ────────────────────────────────────────────────────────────────


func _enemy_scenes() -> Array:
	return [
		load("res://scenes/enemies/slime.tscn"),
		load("res://scenes/enemies/goblin.tscn"),
		load("res://scenes/enemies/beast.tscn"),
	]


func _spawn_enemies() -> void:
	var scenes := _enemy_scenes()
	for i in START_ENEMIES:
		var enemy: Node3D = scenes[i % scenes.size()].instantiate() as Node3D
		enemy.position = _pick_spawn_point()
		enemies.add_child(enemy)


func _spawn_one() -> void:
	var scenes := _enemy_scenes()
	var enemy: Node3D = scenes[randi() % scenes.size()].instantiate() as Node3D
	# ⚠️ 不能直接 randf 撒点：水里/地图外都有挡墙，怪会卡死。
	enemy.position = _pick_spawn_point()
	enemies.add_child(enemy)


## 刷怪落点：只在能站的地方，离主角至少 SPAWN_MIN_DISTANCE 米。
func _pick_spawn_point() -> Vector3:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var b: Rect2 = map.inside_bounds
	for i in 64:
		var p := Vector3(
				randf_range(b.position.x + 2.0, b.end.x - 2.0),
				0.0,
				randf_range(b.position.y + 2.0, b.end.y - 2.0))
		if not map.is_walkable(p):
			continue
		if player != null and p.distance_to(player.global_position) < SPAWN_MIN_DISTANCE:
			continue
		return p
	# 兜底：出生点周围扫几圈，取第一个"能站、不贴水、且离玩家 ≥ 12m"的点。
	# （以前直接 +6m，会在某些随机种子下把 10 只怪全刷在玩家脸上）
	var anchor: Vector3 = map.spawn
	if player != null:
		anchor = player.global_position
	var b2: Rect2 = map.inside_bounds
	for r in [12.0, 16.0, 20.0, 26.0, 32.0]:
		for k in 16:
			var a: float = k * TAU / 16.0
			var q := Vector3(anchor.x + cos(a) * r, 0.0, anchor.z + sin(a) * r)
			if not b2.has_point(Vector2(q.x, q.z)):
				continue
			if not map.is_walkable(q):
				continue
			if player != null and q.distance_to(player.global_position) < SPAWN_MIN_DISTANCE:
				continue
			return q
	# 最后兜底：沿主路线找一个离玩家 ≥12m 的能站点（保证不会全刷在玩家脚下）
	for i in range(map.path.size() - 1, -1, -1):
		var cell: Vector2i = map.path[i]
		var q2: Vector3 = map.cell_center(cell.x, cell.y)
		if player != null and q2.distance_to(player.global_position) < SPAWN_MIN_DISTANCE:
			continue
		if map.is_walkable(q2):
			return q2
	return map.spawn
