extends Node3D
## 海洋关卡（2026-12-21，**侧视 3D 版**）：立体的海 —— 上就是海面，下就是深海。
##
## 地图：一块横着的海水剖面，世界 **X 水平（左 → 右）**、**Y 竖直（上 → 下）**，
## 所有角色都在 z = 0 的竖直平面上游（`PlayerEffects.swimming = true`：关重力，
## W 往上游 / S 往下潜）。不再是贴地上的三条 z 赛道。
##
## 深度分段（按世界 y，水面在 y = 0）：
##   海面 y > -4 ／ 浅海 -10 < y <= -4 ／ 深海 y <= -10（最底 -18）
## 用户定的规则：
##   · 怪只刷在海面和浅海，而且**不会潜进深海**（深海是躲藏区）
##   · 主角躲在深海时**移速 ×0.55**；在海面**攻击 ×0.7**；在水里（浅海/深海）**攻击 ×1.2**
##   · 三段推进（清完当前段小怪 → 海流屏障放行）；第三段清完 → 最右端升起 BOSS「克苏鲁大章鱼」
##   · 打死 BOSS 清空 + 圣殿门（两个选项，非森林门直接可用）
## 主角机制沿用鲨鱼娘原版（含氧量 / 水温 / 酸碱度）。
##
## 赛道倍率走 `PlayerEffects.set_zone(攻击倍率, 移速倍率)`（离开关卡复位 1.0）。

enum Phase { ADVANCE, BOSS, CLEARED }   # 0=推进 1=BOSS 2=清空（HUD 直接读数值）

const ARENA_HALF_X := 80.0
## 玩家能浮到的最上面（水面附近）/ 能潜到的最下面
const WATER_TOP_Y := -0.4
const ARENA_BOTTOM_Y := -18.0
## 深度分段（从上到下）：海面 / 浅海 / 深海
const SURFACE_BOTTOM_Y := -4.0
const SHALLOW_BOTTOM_Y := -10.0
const BAND_NAMES := ["海面", "浅海", "深海"]
## 赛道倍率：攻击 / 移速
const BAND_ATTACK := [0.7, 1.2, 1.2]
const BAND_MOVE := [1.0, 1.0, 0.55]
## 海流屏障的位置（玩家推到 x 这里会被挡住，直到本段清完）
const GATE_X := [-24.0, 30.0]
## 三段推进：数量 / 强度 / 怪刷在哪一段的哪个 x 区间
## 2026-12-23 调低一点海洋难度：三段强度 ×0.85 / ×1.0 / ×1.15（原来 ×1.0 / ×1.2 / ×1.4），怪数不变 8 / 10 / 12。
const SECTIONS := [
	{"count": 8, "scale": 0.85, "x0": -66.0, "x1": -30.0},
	{"count": 10, "scale": 1.0, "x0": -18.0, "x1": 24.0},
	{"count": 12, "scale": 1.15, "x0": 36.0, "x1": 70.0},
]
const BOSS_X := 62.0
const BOSS_Y := -5.0
const PLAYER_START := Vector3(-74.0, -2.0, 0.0)
## 普通怪不进深海：y 最低只到浅海/深海分界（-10）上面 0.6m
const ENEMY_DEEP_LIMIT := -9.4
## 怪最高也不浮出水面
const ENEMY_TOP_LIMIT := -0.7
const PLAYER_GATE_GAP := 0.8
const ARENA_SIDE_MARGIN := 1.0

const BOSS_SCENE := preload("res://scenes/enemies/boss_octopus.tscn")
const GATE_SCRIPT := preload("res://scripts/world/temple_gate.gd")
const BACKDROP_TEX := "res://assets/sprites/ocean/backdrop.png"
const ENEMY_PATHS := [
	"res://scenes/enemies/slime.tscn",
	"res://scenes/enemies/goblin.tscn",
	"res://scenes/enemies/beast.tscn",
	"res://scenes/enemies/acid_spitter.tscn",
]
## 背景板：贴图纵向覆盖世界 y ∈ [+24, -32]，横向可平铺（64px 一重复）
const BACKDROP_TOP_Y := 24.0
const BACKDROP_BOTTOM_Y := -32.0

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
var _current_band: int = 0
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
	# 侧视游泳模式：关重力、X/Y 平面移动；离开关卡时在 _exit_tree 复位
	PlayerEffects.set_swimming(true)
	PlayerEffects.set_zone(BAND_ATTACK[0], BAND_MOVE[0])
	_build_backdrop()
	_build_gates()
	for e in enemies.get_children():
		e.queue_free()
	call_deferred("_place_player")
	EventBus.enemy_died.connect(_on_enemy_died)
	if SaveSystem.consume_pending_load():
		_load_save_after_ready()
	else:
		_start_section(0)
	print("[海洋] 侧视 3D：上=海面 / 中=浅海 / 下=深海；三段推进后是克苏鲁大章鱼")


func _place_player() -> void:
	_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player != null:
		_player.global_position = PLAYER_START


func _load_save_after_ready() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	SaveSystem.load_game(SaveSystem.pending_slot())


# ── 背景板（竖直的海水剖面）与海流屏障 ────────────────────────────────


func _build_backdrop() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(360.0, BACKDROP_TOP_Y - BACKDROP_BOTTOM_Y)
	var mi := MeshInstance3D.new()
	mi.name = "Backdrop"
	mi.mesh = quad
	mi.position = Vector3(0.0, (BACKDROP_TOP_Y + BACKDROP_BOTTOM_Y) * 0.5, -8.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.texture_repeat = true
	if ResourceLoader.exists(BACKDROP_TEX):
		mat.albedo_texture = load(BACKDROP_TEX)
		mat.uv1_scale = Vector3(360.0 / 64.0, 1.0, 1.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# 水面的那条亮线（y = 0）
	var line := MeshInstance3D.new()
	var lq := QuadMesh.new()
	lq.size = Vector2(360.0, 0.22)
	line.mesh = lq
	line.position = Vector3(0.0, 0.0, -7.5)
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.albedo_color = Color(0.9, 0.98, 1.0, 0.55)
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line.material_override = lm
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(line)


## 海流屏障：竖着拦在整条水柱上的半透明水墙（只挡玩家；怪能穿）。
func _build_gates() -> void:
	_gate_visuals.clear()
	var height := -ARENA_BOTTOM_Y
	for x in GATE_X:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.35, height, 0.8)
		mi.mesh = bm
		mi.position = Vector3(x, ARENA_BOTTOM_Y * 0.5, 0.0)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.55, 0.85, 1.0, 0.30)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_gate_visuals.append(mi)


## 侧视海洋不显示俯视小地图（那个是朝下的正交相机，这里没有地面可看）。
func show_minimap() -> bool:
	return false


# ── 每帧 ───────────────────────────────────────────────────────────────


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player != null and is_instance_valid(_player):
		_apply_band()
		_clamp_player()
	_clamp_enemies()
	if phase == Phase.ADVANCE and _wave_active and _alive_enemies() == 0:
		_on_wave_cleared()


func _exit_tree() -> void:
	PlayerEffects.set_swimming(false)
	PlayerEffects.set_zone(1.0, 1.0)


## 世界 y → 深度分段：0 海面（上） / 1 浅海（中） / 2 深海（下）
func band_at(y: float) -> int:
	if y > SURFACE_BOTTOM_Y:
		return 0
	if y > SHALLOW_BOTTOM_Y:
		return 1
	return 2


func current_band() -> int:
	return _current_band


func current_band_name() -> String:
	return BAND_NAMES[_current_band]


func _apply_band() -> void:
	_current_band = band_at(_player.global_position.y)
	PlayerEffects.set_zone(BAND_ATTACK[_current_band], BAND_MOVE[_current_band])


## 边界 + 还没打开的海流屏障（只挡玩家）。
func _clamp_player() -> void:
	var p: Vector3 = _player.global_position
	var body := _player as CharacterBody3D
	var top := WATER_TOP_Y
	var bottom := ARENA_BOTTOM_Y + 0.6
	if _next_gate_index < GATE_X.size():
		var gx: float = GATE_X[_next_gate_index]
		if p.x > gx - PLAYER_GATE_GAP:
			p.x = gx - PLAYER_GATE_GAP
			if body != null and body.velocity.x > 0.0:
				body.velocity.x = 0.0
	p.x = clampf(p.x, -ARENA_HALF_X + ARENA_SIDE_MARGIN, ARENA_HALF_X - ARENA_SIDE_MARGIN)
	if p.y > top:
		p.y = top
		if body != null and body.velocity.y > 0.0:
			body.velocity.y = 0.0
	elif p.y < bottom:
		p.y = bottom
		if body != null and body.velocity.y < 0.0:
			body.velocity.y = 0.0
	p.z = 0.0
	if body != null and absf(body.velocity.z) > 0.0 and _player.global_position.distance_to(p) < 0.01:
		body.velocity.z = 0.0
	_player.global_position = p


## 普通怪不进深海（y >= ENEMY_DEEP_LIMIT）、也不浮出水面；BOSS 除外。
func _clamp_enemies() -> void:
	for e in enemies.get_children():
		if e == null or not is_instance_valid(e) or not (e is Node3D):
			continue
		if e.is_in_group("boss"):
			continue
		if e.has_method("is_dead") and e.is_dead():
			continue
		var ep: Vector3 = (e as Node3D).global_position
		var changed := false
		if ep.y < ENEMY_DEEP_LIMIT:
			ep.y = ENEMY_DEEP_LIMIT
			changed = true
		elif ep.y > ENEMY_TOP_LIMIT:
			ep.y = ENEMY_TOP_LIMIT
			changed = true
		if ep.z != 0.0:
			ep.z = 0.0
			changed = true
		if changed:
			(e as Node3D).global_position = ep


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
	# 海洋专属外形（果冻水母 / 珊瑚蟹 / 鮟鱇鱼，见 Ocean-Art 美术包）：只换贴图变体，AI 与数值不变。
	# 喷酸怪没有海洋变体，保持原样。
	if str(node.get("monster_id")) in ["slime", "goblin", "beast"]:
		node.set("sprite_variant", "ocean")
	if "element" in node:
		node.set("element", _elements[randi() % _elements.size()])
	if "power_scale" in node:
		node.set("power_scale", float(s["scale"]))
	if "attack_windup" in node:
		node.set("attack_windup", 0.45)
	enemies.add_child(node)
	# 怪只刷在海面（上，45%）或浅海（中，55%）；深海不刷
	var y := randf_range(-3.6, -0.9) if randf() < 0.45 else randf_range(-9.3, -4.4)
	node.global_position = Vector3(randf_range(float(s["x0"]), float(s["x1"])), y, 0.0)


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
	SkillRing.spawn(Vector3(GATE_X[index], ARENA_BOTTOM_Y * 0.5 + 4.0, 0.0), 6.0, Color(0.6, 0.9, 1.0))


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
	_boss.global_position = Vector3(BOSS_X, BOSS_Y, 0.0)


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


## 圣殿门：立在水面上的门（门框在 y≈0 一带，玩家浮到海面附近就能按 F）。
func _spawn_temple_gate() -> void:
	var gate := Area3D.new()
	gate.name = "TempleGate"
	gate.set_script(GATE_SCRIPT)
	gate.set("source_dimension", Dimensions.current_id)
	gate.position = Vector3(BOSS_X, -1.5, 0.0)
	add_child(gate)


func _save_progress() -> void:
	if not _restoring:
		SaveSystem.save_game()


# ── HUD / 存档 ─────────────────────────────────────────────────────────


func progress_text() -> String:
	return "海洋 · 第 %d/3 段 · %s · 剩 %d 只" % [
			section + 1, BAND_NAMES[_current_band], _alive_enemies()]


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
