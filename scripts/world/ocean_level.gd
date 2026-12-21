extends Node3D
## 海洋关卡（2026-12-21）：**横向**长条地图，从左打到右，三条赛道。
##
## 地图：x ∈ [-80, 80] 的横向竞技场；z 方向分成三条赛道：
##   上 = 海面（z -18..-6） / 中 = 浅海（z -6..6） / 下 = 深海（z 6..18）
## 用户定的规则：
##   · 怪主要刷在海面和浅海，而且**不会进深海**（深海是躲藏区）
##   · 主角躲在深海时**移速 ×0.55**；在海面**攻击 ×0.7**；在水里（浅海/深海）**攻击 ×1.2**
##   · 三段推进：清完当前段的小怪，海流屏障才放行（屏障只挡玩家，怪能穿）
##   · 第三段清完 → 最右端升起 BOSS「克苏鲁大章鱼」；打死它清空、放圣殿门
## 主角机制沿用鲨鱼娘原版（含氧量 / 水温 / 酸碱度）。
##
## 赛道倍率通过 `PlayerEffects.set_zone(攻击倍率, 移速倍率)` 生效（离开关卡时复位 1.0）。

enum Phase { ADVANCE, BOSS, CLEARED }   # 0=推进 1=BOSS 2=清空（HUD 直接读数值）

const ARENA_HALF_X := 80.0
const ARENA_HALF_Z := 18.0
## 每条赛道 12m 高（z 方向）
const LANE_HALF_Z := 6.0
const LANE_NAMES := ["海面", "浅海", "深海"]
## 赛道倍率：攻击 / 移速
const LANE_ATTACK := [0.7, 1.2, 1.2]
const LANE_MOVE := [1.0, 1.0, 0.55]
## 海流屏障的位置（玩家推到这里会被挡住，直到本段清完）
const GATE_X := [-24.0, 30.0]
## 三道推进：数量 / 强度 / 怪刷在哪一段的哪个 x 区间
const SECTIONS := [
	{"count": 8, "scale": 1.0, "x0": -66.0, "x1": -30.0},
	{"count": 10, "scale": 1.2, "x0": -18.0, "x1": 24.0},
	{"count": 12, "scale": 1.4, "x0": 36.0, "x1": 70.0},
]
const BOSS_X := 62.0
const PLAYER_START_X := -74.0
## 怪最多走到浅海/深海边界前 0.6m，不进入深海
const ENEMY_DEEP_LIMIT := 5.4
const PLAYER_GATE_GAP := 0.8

const BOSS_SCENE := preload("res://scenes/enemies/boss_octopus.tscn")
const GATE_SCRIPT := preload("res://scripts/world/temple_gate.gd")
const WATER_TEX := "res://assets/sprites/ocean/water.png"
const ENEMY_PATHS := [
	"res://scenes/enemies/slime.tscn",
	"res://scenes/enemies/goblin.tscn",
	"res://scenes/enemies/beast.tscn",
	"res://scenes/enemies/acid_spitter.tscn",
]

@onready var enemies: Node3D = $Enemies

var phase: int = Phase.ADVANCE
var section: int = 0
var _wave_active: bool = false
var _next_gate_index: int = 0
var _gate_visuals: Array = []
var _boss: Node3D = null
var _player: Node3D = null
var _enemy_scenes: Array[PackedScene] = []
var _elements: Array[int] = []
var _current_lane: int = 1
var _restoring: bool = false


func _ready() -> void:
	add_to_group("level")
	var hero_id := Dimensions.hero_sprite(Dimensions.current_id)
	if hero_id != "":
		Mage.set_hero(Dimensions.hero_mage(Dimensions.current_id))
		HeroStats.setup(hero_id)
	for kind in Dimensions.theme().get("enemies", []):
		_elements.append(int(kind))
	if _elements.is_empty():
		_elements = [Elements.Kind.WATER, Elements.Kind.ICE]
	for path in ENEMY_PATHS:
		if ResourceLoader.exists(path):
			_enemy_scenes.append(load(path))
	_build_water()
	_build_walls()
	_build_gates()
	for e in enemies.get_children():
		e.queue_free()
	call_deferred("_place_player")
	EventBus.enemy_died.connect(_on_enemy_died)
	if SaveSystem.consume_pending_load():
		_load_save_after_ready()
	else:
		_start_section(0)
	print("[海洋] 横向三段赛道（海面 / 浅海 / 深海），3 段推进后是克苏鲁大章鱼")


func _place_player() -> void:
	_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player != null:
		_player.global_position = Vector3(PLAYER_START_X, 0.0, 0.0)


func _load_save_after_ready() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	SaveSystem.load_game(SaveSystem.pending_slot())


# ── 水面与墙 ───────────────────────────────────────────────────────────


func _build_water() -> void:
	# 三条赛道各铺一块水面：海面最亮、浅海居中、深海最暗
	var colors := [Color(0.84, 0.95, 1.0), Color(0.52, 0.76, 0.96), Color(0.22, 0.40, 0.68)]
	for i in 3:
		_add_quad(Vector3(0.0, 0.02, (float(i) - 1.0) * LANE_HALF_Z * 2.0),
				Vector2(ARENA_HALF_X * 2.0, LANE_HALF_Z * 2.0), colors[i], 1.0, true)
	# 赛道分界的浪花线（海面/浅海、浅海/深海）
	for z in [-LANE_HALF_Z, LANE_HALF_Z]:
		_add_quad(Vector3(0.0, 0.03, z), Vector2(ARENA_HALF_X * 2.0, 0.3), Color(0.95, 1.0, 1.0), 0.55, false)
	# 竞技场上下沿的浪花
	for z in [-ARENA_HALF_Z, ARENA_HALF_Z]:
		_add_quad(Vector3(0.0, 0.03, z), Vector2(ARENA_HALF_X * 2.0, 0.7), Color(0.88, 0.97, 1.0), 0.6, false)
	# 左右两端的边线
	for x in [-ARENA_HALF_X, ARENA_HALF_X]:
		_add_quad(Vector3(x, 0.03, 0.0), Vector2(0.6, ARENA_HALF_Z * 2.0), Color(0.88, 0.97, 1.0), 0.5, false)


func _add_quad(at: Vector3, size: Vector2, color: Color, alpha: float, textured: bool) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.position = at
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if textured and ResourceLoader.exists(WATER_TEX):
		mat.albedo_texture = load(WATER_TEX)
		mat.uv1_scale = Vector3(size.x / 5.0, size.y / 5.0, 1.0)
	if alpha < 0.999:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "Walls"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var h := 3.0
	var segs := [
		[Vector3(0.0, h * 0.5, -ARENA_HALF_Z - 0.4), Vector3(ARENA_HALF_X * 2.0 + 2.0, h, 0.8)],
		[Vector3(0.0, h * 0.5, ARENA_HALF_Z + 0.4), Vector3(ARENA_HALF_X * 2.0 + 2.0, h, 0.8)],
		[Vector3(-ARENA_HALF_X - 0.4, h * 0.5, 0.0), Vector3(0.8, h, ARENA_HALF_Z * 2.0 + 2.0)],
		[Vector3(ARENA_HALF_X + 0.4, h * 0.5, 0.0), Vector3(0.8, h, ARENA_HALF_Z * 2.0 + 2.0)],
	]
	for s in segs:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = s[1]
		shape.shape = box
		shape.position = s[0]
		body.add_child(shape)


## 海流屏障：只挡玩家的"水流墙"（怪可以穿过）。用纯视觉表示。
func _build_gates() -> void:
	_gate_visuals.clear()
	for x in GATE_X:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.35, 2.4, ARENA_HALF_Z * 2.0)
		mi.mesh = bm
		mi.position = Vector3(x, 1.2, 0.0)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.55, 0.85, 1.0, 0.32)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.emission_enabled = false
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_gate_visuals.append(mi)


# ── 每帧 ───────────────────────────────────────────────────────────────


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player != null and is_instance_valid(_player):
		_apply_lane()
		_clamp_player()
	_clamp_enemies_to_lanes()
	if phase == Phase.ADVANCE and _wave_active and _alive_enemies() == 0:
		_on_wave_cleared()


func _exit_tree() -> void:
	PlayerEffects.set_zone(1.0, 1.0)


## z 坐标 → 赛道：0 海面 / 1 浅海 / 2 深海
func lane_at(z: float) -> int:
	if z < -LANE_HALF_Z:
		return 0
	if z > LANE_HALF_Z:
		return 2
	return 1


func current_lane() -> int:
	return _current_lane


func current_lane_name() -> String:
	return LANE_NAMES[_current_lane]


func _apply_lane() -> void:
	_current_lane = lane_at(_player.global_position.z)
	PlayerEffects.set_zone(LANE_ATTACK[_current_lane], LANE_MOVE[_current_lane])


## 挡在还没打开的海流屏障前（只挡玩家）。
func _clamp_player() -> void:
	if _next_gate_index >= GATE_X.size():
		return
	var gx: float = GATE_X[_next_gate_index]
	if _player.global_position.x > gx - PLAYER_GATE_GAP:
		_player.global_position.x = gx - PLAYER_GATE_GAP
		var body := _player as CharacterBody3D
		if body != null and body.velocity.x > 0.0:
			body.velocity.x = 0.0


## 普通怪不进深海：z 超过浅海/深海边界前就拦回来（BOSS 除外）。
func _clamp_enemies_to_lanes() -> void:
	for e in enemies.get_children():
		if e == null or not is_instance_valid(e) or not (e is Node3D):
			continue
		if e.is_in_group("boss"):
			continue
		if e.has_method("is_dead") and e.is_dead():
			continue
		var p: Vector3 = (e as Node3D).global_position
		if p.z > ENEMY_DEEP_LIMIT:
			p.z = ENEMY_DEEP_LIMIT
			(e as Node3D).global_position = p


func _alive_enemies() -> int:
	var n := 0
	for e in enemies.get_children():
		if e != null and is_instance_valid(e) and e.has_method("is_dead") and not e.is_dead():
			n += 1
	return n


# ── 三段推进 ───────────────────────────────────────────────────────────


func _start_section(idx: int) -> void:
	section = clampi(idx, 0, SECTIONS.size() - 1)
	_wave_active = true
	var s: Dictionary = SECTIONS[section]
	for i in int(s["count"]):
		_spawn_wave_enemy(s)
	EventBus.camera_shake_requested.emit(0.25, 0.25)


func _spawn_wave_enemy(s: Dictionary) -> void:
	if _enemy_scenes.is_empty():
		return
	var scene: PackedScene = _enemy_scenes[randi() % _enemy_scenes.size()]
	var node := scene.instantiate() as Node3D
	if node == null:
		return
	if "element" in node:
		node.set("element", _elements[randi() % _elements.size()])
	if "power_scale" in node:
		node.set("power_scale", float(s["scale"]))
	if "attack_windup" in node:
		node.set("attack_windup", 0.45)
	enemies.add_child(node)
	# 怪只刷在海面（上）或浅海（中）：45% 海面，55% 浅海
	var z := randf_range(-16.0, -7.5) if randf() < 0.45 else randf_range(-4.5, 4.5)
	node.global_position = Vector3(randf_range(float(s["x0"]), float(s["x1"])), 0.0, z)


func _on_wave_cleared() -> void:
	_wave_active = false
	if section < SECTIONS.size() - 1:
		_open_gate(section)
		_next_gate_index = section + 1
		_start_section(section + 1)
		_save_progress()
	else:
		_begin_boss()


func _open_gate(index: int) -> void:
	if index >= 0 and index < _gate_visuals.size():
		var g = _gate_visuals[index]
		if g != null and is_instance_valid(g):
			g.queue_free()
		_gate_visuals[index] = null
	EventBus.camera_shake_requested.emit(0.3, 0.25)
	SkillRing.spawn(Vector3(GATE_X[index], 0.0, 0.0), 6.0, Color(0.6, 0.9, 1.0))


# ── BOSS ───────────────────────────────────────────────────────────────


func _begin_boss() -> void:
	phase = Phase.BOSS
	_wave_active = false
	for e in enemies.get_children():
		if e != null and is_instance_valid(e) and e.has_method("retreat"):
			if e.has_method("is_dead") and e.is_dead():
				continue
			e.retreat()
	_spawn_boss()
	EventBus.camera_shake_requested.emit(0.7, 0.5)
	_save_progress()


func _spawn_boss() -> void:
	if _boss != null and is_instance_valid(_boss):
		return
	_boss = BOSS_SCENE.instantiate() as Node3D
	if _boss == null:
		return
	enemies.add_child(_boss)
	_boss.global_position = Vector3(BOSS_X, 0.0, 0.0)


func current_boss() -> Node3D:
	if _boss != null and is_instance_valid(_boss) and _boss.is_inside_tree() \
			and _boss.has_method("is_dead") and not _boss.is_dead():
		return _boss
	return null


func _on_enemy_died(node: Node, _pos: Vector3) -> void:
	if node == _boss:
		_on_boss_defeated()


func _on_boss_defeated() -> void:
	if phase == Phase.CLEARED:
		return
	phase = Phase.CLEARED
	EventBus.camera_shake_requested.emit(0.5, 0.4)
	TempleProgress.mark_cleared(Dimensions.current_id)
	if get_node_or_null("TempleGate") == null:
		_spawn_temple_gate()
	_save_progress()


func _spawn_temple_gate() -> void:
	var gate := Area3D.new()
	gate.name = "TempleGate"
	gate.set_script(GATE_SCRIPT)
	gate.set("source_dimension", Dimensions.current_id)
	gate.position = Vector3(BOSS_X, 0.0, 0.0)
	add_child(gate)


func _save_progress() -> void:
	if not _restoring:
		SaveSystem.save_game()


# ── HUD / 小地图 / 存档 ────────────────────────────────────────────────


func minimap_bounds() -> Rect2:
	return Rect2(-ARENA_HALF_X, -ARENA_HALF_Z, ARENA_HALF_X * 2.0, ARENA_HALF_Z * 2.0)


func progress_text() -> String:
	return "海洋 · 第 %d/3 段 · %s · 剩 %d 只" % [
			section + 1, LANE_NAMES[_current_lane], _alive_enemies()]


func phase_name() -> String:
	match phase:
		Phase.BOSS:
			return "BOSS"
		Phase.CLEARED:
			return "清空"
	return "推进"


func to_dict() -> Dictionary:
	var d := {"phase": phase, "section": section}
	if _boss != null and is_instance_valid(_boss):
		d["boss_health"] = float(_boss.health)
	return d


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	_restoring = true
	phase = int(data.get("phase", 0))
	section = clampi(int(data.get("section", 0)), 0, SECTIONS.size() - 1)
	for e in enemies.get_children():
		e.queue_free()
	_next_gate_index = GATE_X.size()
	for i in _gate_visuals.size():
		if _gate_visuals[i] != null and is_instance_valid(_gate_visuals[i]):
			_gate_visuals[i].queue_free()
		_gate_visuals[i] = null
	if phase == Phase.CLEARED:
		_wave_active = false
		if get_node_or_null("TempleGate") == null:
			_spawn_temple_gate()
	elif phase == Phase.BOSS:
		_wave_active = false
		if _boss == null or not is_instance_valid(_boss):
			_spawn_boss()
			if _boss != null:
				_boss.set("health", clampf(float(data.get("boss_health", _boss.max_health)),
						1.0, _boss.max_health))
	else:
		_next_gate_index = mini(section, GATE_X.size())
		for i in _next_gate_index:
			if _gate_visuals[i] != null and is_instance_valid(_gate_visuals[i]):
				_gate_visuals[i].queue_free()
			_gate_visuals[i] = null
		_start_section(section)
	_restoring = false
