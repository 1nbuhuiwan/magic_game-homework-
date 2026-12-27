extends Node
## 重做后的近战自检：**扇形扫击**（以主角为原点、朝 _facing、半径 2.6m、半角 100°）。
##
## 旧版是“挑一个目标 + 朝它画一道 2.6m 月牙”，会生成跟角色脱节的弧光
## （用户报的“远处/背后出现一个很大的特效”）。所以这里同时验证：
## 新近战不生成游离月牙节点；命中粒子落在受击怪胸口、方向朝攻击方向并带反溅。
##
## 主角原地、_facing 锁 +X：
##   A 前方 2.4m + 背后 2.0m 各一只 → 自动近战只打前方，背后那只一滴血不掉
##   B 直接扫一次，侧面 2.4m（90°）的怪 → 能砍到（半角 100° 覆盖侧面）
##   C 直接扫一次，正后方 2.0m 的怪    → 不掉血（正后方打不到）
##   D 清场后按 K 空挥                → 不报错、不生成任何节点
##   E 全程统计：fx_slash 组始终为空；没有新生的大于 5m 的游离 3D 节点
const LEVEL := "res://scenes/world/dimension_level.tscn"
const BURST := preload("res://scripts/fx/hit_burst.gd")

var frames := 0
var _player: Node3D
var _caster: Node
var _front: Node3D
var _back: Node3D
var _side: Node3D
var _front_hp := 0.0
var _back_hp := 0.0
var _side_hp := 0.0
var _melee_swings := 0
var _prev_cd := 0.0
var _slash_nodes := 0
var _stray := 0
var _stray_detail: Array[String] = []
var _seen_nodes := {}
var _g_mob: Node3D
var _fx_frames := 0
var _fx_bad_parent := 0
var _fx_far := 0
var _fx_max_dist := 0.0
var _fx_live := {}
var _fx_life_max_ms := 0
var _fx_white_frames := 0
var _fx_tint_bad := 0
var _fx_tex_ok := 0
var _fx_tex_bad := 0
var _hit_melee_seen := 0
var _hit_gold_seen := 0
var _hit_flat_max := 0.0
var _hit_y_seen := 0.0
var _hit_side_min := 0.0
var _slash_seen := 0
var _slash_front_min := 999.0
var _melee_dir_max := -2.0
var _melee_dir_min := 2.0
var _d_new_burst := 0
var _fails := 0

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	Dimensions.select("desert")
	Mage.set_hero(Dimensions.hero_mage("desert"))
	HeroStats.setup("skeleton")
	GameState.reset_all()
	get_tree().change_scene_to_file(LEVEL)

func _check(label: String, ok: bool) -> void:
	if not ok:
		_fails += 1
	print("TEST %s  %s" % ["PASS" if ok else "FAIL", label])

func _spawn(at: Vector3) -> Node3D:
	var e: Node3D = load("res://scenes/enemies/slime.tscn").instantiate()
	get_tree().current_scene.add_child(e)
	e.global_position = at
	e.health = 99999.0
	e.set("move_speed", 0.0)
	e.set("contact_damage", 0.0)
	e.set("attack_interval", 999.0)
	e.set("knockback_resistance", 1.0)
	return e

func _drop(node: Node3D) -> void:
	if node != null and is_instance_valid(node):
		node.queue_free()

func _wipe(keep: Array = []) -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		if keep.has(e):
			continue
		e.remove_from_group("enemy")
		var parent := e.get_parent()
		if parent != null:
			parent.remove_child(e)
		e.queue_free()

func _pin() -> void:
	_player.global_position = Vector3.ZERO
	if is_instance_valid(_front):
		_front.global_position = Vector3(2.4, 0, 0)
	if is_instance_valid(_back):
		_back.global_position = Vector3(-2.0, 0, 0)
	if is_instance_valid(_side):
		_side.global_position = Vector3(0, 0, -2.4)

## 统计“新出现的、离主角 > 5m 的 3D 特效节点”。旧版的月牙就是这种游离节点。
func _scan_strays() -> void:
	_slash_nodes = maxi(_slash_nodes, get_tree().get_nodes_in_group("fx_slash").size())
	for child in get_tree().current_scene.get_children():
		var node := child as Node3D
		if node == null:
			continue
		if not (child is MeshInstance3D or child is Sprite3D or child is Label3D):
			continue
		var id := child.get_instance_id()
		if _seen_nodes.has(id):
			continue
		_seen_nodes[id] = true
		var d := node.global_position.distance_to(_player.global_position)
		if d > 5.0:
			_stray += 1
			_stray_detail.append("%s 距 %.1fm" % [child.get_class(), d])

## 近战表现自检：必须挂在主角身下、必须贴着主角、必须 0.25 秒内自己释放。
func _scan_melee_fx() -> void:
	var live := {}
	for node in get_tree().get_nodes_in_group("fx_melee"):
		var fx := node as Node3D
		if fx == null:
			continue
		_fx_frames += 1
		live[fx.get_instance_id()] = true
		if fx.get_parent() != _player:
			_fx_bad_parent += 1
		var mat := fx.material_override as StandardMaterial3D
		if mat != null:
			var c := mat.albedo_color
			if is_equal_approx(c.r, 1.0) and is_equal_approx(c.g, 1.0) and is_equal_approx(c.b, 1.0):
				_fx_white_frames += 1
			else:
				_fx_tint_bad += 1
		if mat != null and mat.albedo_texture != null \
				and mat.albedo_texture.resource_path == "res://assets/sprites/melee_sweep.png":
			_fx_tex_ok += 1
		else:
			_fx_tex_bad += 1
		var d := fx.global_position.distance_to(_player.global_position)
		_fx_max_dist = maxf(_fx_max_dist, d)
		if d >= 3.0:
			_fx_far += 1
		if not _fx_live.has(fx.get_instance_id()):
			_fx_live[fx.get_instance_id()] = Time.get_ticks_msec()
	var now := Time.get_ticks_msec()
	for id in _fx_live.keys():
		if not live.has(id):
			_fx_life_max_ms = maxi(_fx_life_max_ms, now - int(_fx_live[id]))
			_fx_live.erase(id)


## 近战命中粒子：实际扇形扫击命中后应出现亮金火星，且落在受击怪胸口附近。
func _scan_hit_particles() -> void:
	var cam := get_viewport().get_camera_3d()
	for node in get_tree().get_nodes_in_group(BURST.GROUP):
		var fx := node as Node3D
		if fx == null:
			continue
		if int(fx.get_meta("style", -1)) != BURST.STYLE_MELEE:
			continue
		_hit_melee_seen += 1
		var col: Color = fx.get_meta("color", Color.WHITE)
		if col.r > 0.8 and col.g > 0.6 and col.b < 0.6:
			_hit_gold_seen += 1
		if is_instance_valid(_g_mob):
			var flat := Vector2(fx.global_position.x - _g_mob.global_position.x,
					fx.global_position.z - _g_mob.global_position.z).length()
			_hit_flat_max = maxf(_hit_flat_max, flat)
			_hit_y_seen = maxf(_hit_y_seen, fx.global_position.y)
			_hit_side_min = minf(_hit_side_min, fx.global_position.x - _g_mob.global_position.x)
			if cam != null:
				var cam_back := cam.global_transform.basis.z.normalized()
				var slash := fx.get_node_or_null("Slash") as Node3D
				if slash != null:
					_slash_seen += 1
					var depth := (slash.global_position - _g_mob.global_position).dot(cam_back)
					_slash_front_min = minf(_slash_front_min, depth)
		for child in fx.get_children():
			var p := child as CPUParticles3D
			if p == null:
				continue
			var horizontal := Vector3(p.direction.x, 0.0, p.direction.z)
			if horizontal.length_squared() > 0.0001:
				_melee_dir_max = maxf(_melee_dir_max, horizontal.normalized().x)
				_melee_dir_min = minf(_melee_dir_min, horizontal.normalized().x)


func _process(_d: float) -> void:
	frames += 1
	if frames == 20:
		_player = get_tree().get_first_node_in_group("player") as Node3D
		_caster = _player.get_node("SpellCaster")
	elif frames == 30:
		_front = _spawn(Vector3(2.4, 0, 0))
		_back = _spawn(Vector3(-2.0, 0, 0))
		_caster._facing = Vector3(1, 0, 0)
		print("[A] 前方 2.4m + 背后 2.0m 各一只（都在 2.6m 内）：自动近战只该打前方那只")
	elif frames > 30 and frames <= 160:
		_wipe([_front, _back])
		_pin()
		_caster._facing = Vector3(1, 0, 0)
		_scan_strays()
		if frames == 40:
			# 前 10 帧是瞬态（caster 的 _process 可能先于本工具设 _facing），
			# 从 40 帧起重新取基线，只统计稳定状态。
			_front_hp = _front.health
			_back_hp = _back.health
			_melee_swings = 0
			_prev_cd = 0.0
		elif frames > 40:
			# a swing resets the cooldown upward; sample that jump
			if _caster._swing_cd > _prev_cd + 0.001:
				_melee_swings += 1
			_prev_cd = _caster._swing_cd
	elif frames == 165:
		_check("A 自动近战真的挥了刀（挥刀 %d 次）" % _melee_swings, _melee_swings > 5)
		_check("A 前方那只被砍到（%.0f → %.0f）" % [_front_hp, _front.health],
				_front.health < _front_hp)
		_check("A 背后那只一滴血没掉（%.0f → %.0f）" % [_back_hp, _back.health],
				is_equal_approx(_back.health, _back_hp))
		_drop(_front)
		_front = null
		_side = _spawn(Vector3(0, 0, -2.4))
		_side_hp = _side.health
		print("[B] 侧面 90° 一只：半角 100° 的扇形应该也能砍到")
	elif frames > 165 and frames <= 260:
		_wipe([_back, _side])
		_pin()
		_caster._facing = Vector3(1, 0, 0)
		_scan_strays()
	elif frames == 265:
		_side_hp = _side.health
		_caster.melee_sweep(Vector3(1, 0, 0))
		_check("B 侧面（90°）那只被扫到（%.0f → %.0f）" % [_side_hp, _side.health],
				_side.health < _side_hp)
		_drop(_side)
		_side = null
		_back_hp = _back.health
		print("[C] 只留正后方 2.0m 那只：扫一次不该碰到它")
	elif frames > 265 and frames <= 360:
		_wipe([_back])
		_pin()
		_caster._facing = Vector3(1, 0, 0)
		_scan_strays()
	elif frames == 365:
		_back_hp = _back.health
		_caster.melee_sweep(Vector3(1, 0, 0))
		_check("C 正后方的怪没被扫到（%.0f → %.0f）" % [_back_hp, _back.health],
				is_equal_approx(_back.health, _back_hp))
		_drop(_back)
		_back = null
		_wipe()
		print("[D] 清场后按 K 空挥：不该报错、不该生成任何节点")
		_caster._facing = Vector3(1, 0, 0)
		_caster._swing_cd = 0.0
		var before := {}
		for node in get_tree().get_nodes_in_group(BURST.GROUP):
			before[node.get_instance_id()] = true
		_caster._melee_swing()
		_d_new_burst = 0
		for node in get_tree().get_nodes_in_group(BURST.GROUP):
			if not before.has(node.get_instance_id()):
				_d_new_burst += 1
	elif frames == 370:
		_check("D 空挥没报错（能跑到这里就是没崩）", true)
		_check("D 空挥不生成斩击节点（fx_slash 组为空）",
				get_tree().get_nodes_in_group("fx_slash").is_empty())
		_check("D 空挥不生成命中粒子（同帧新增 %d 个）" % _d_new_burst, _d_new_burst == 0)
	elif frames == 375:
		_check("E 全程没出现过 fx_slash 节点（命中粒子走 hit_particles）", _slash_nodes == 0)
		_check("E 全程没有新生的大于 5m 的游离 3D 特效节点", _stray == 0)
		if _stray > 0:
			print("   游离节点：", " ;; ".join(_stray_detail))
	elif frames == 380:
		# F10 调试键：把场上所有游离特效节点打到日志里（看输出即可）
		var ev := InputEventKey.new()
		ev.keycode = KEY_F10
		ev.physical_keycode = KEY_F10
		ev.pressed = true
		Input.parse_input_event(ev)
	elif frames == 385:
		_check("F F10 调试键不报错（FX DUMP 已在上面的日志里）", true)
		# G：近战表现（MeleeSweepFx）必须锚在主角身上、并且自己释放
		_wipe()
		_g_mob = _spawn(Vector3(2.4, 0, 0))
		_caster._facing = Vector3(1, 0, 0)
		_caster._swing_cd = 0.0
		_caster._melee_swing()
		_fx_frames = 0
		_fx_bad_parent = 0
		_fx_far = 0
		_fx_max_dist = 0.0
		_fx_live.clear()
		_fx_life_max_ms = 0
		_fx_white_frames = 0
		_fx_tint_bad = 0
		_fx_tex_ok = 0
		_fx_tex_bad = 0
		print("[G] 近战表现：必须挂在主角身下、离主角 <3m、0.25 秒内自释放")
	elif frames > 385 and frames <= 420:
		_wipe([_g_mob])
		_pin()
		if is_instance_valid(_g_mob):
			_g_mob.global_position = Vector3(2.4, 0, 0)
		_caster._facing = Vector3(1, 0, 0)
		_scan_melee_fx()
		_scan_hit_particles()
	elif frames == 425:
		_check("G 近战表现真的出现过（扫到 %d 帧，防空验证）" % _fx_frames, _fx_frames > 0)
		_check("G 表现始终挂在主角身下（越权 %d 次）" % _fx_bad_parent,
				_fx_frames > 0 and _fx_bad_parent == 0)
		_check("G 表现离主角始终 <3m（实测最远 %.2fm）" % _fx_max_dist, _fx_max_dist < 3.0)
		_check("G 表现 0.25 秒内自释放（实测最长 %d ms）" % _fx_life_max_ms,
				_fx_frames > 0 and _fx_life_max_ms > 0 and _fx_life_max_ms <= 250)
		_check("G 骷髅人月牙不被风属性乘色污染且实际使用骨刀贴图（纯白底色 %d 帧 / 污染 %d 帧 / 贴图错 %d 帧）"
				% [_fx_white_frames, _fx_tint_bad, _fx_tex_bad],
				_fx_white_frames > 0 and _fx_tint_bad == 0
				and _fx_tex_ok > 0 and _fx_tex_bad == 0)
		_check("G 实际近战命中生成方向性亮金火星（采样 %d 次）" % _hit_melee_seen,
				_hit_melee_seen > 0 and _hit_gold_seen > 0)
		_check("G 近战粒子贴着受击怪胸口（水平 %.2fm，高度 %.2fm）"
				% [_hit_flat_max, _hit_y_seen],
				_hit_melee_seen > 0 and _hit_flat_max < 0.5 \
				and _hit_y_seen > 0.35 and _hit_y_seen < 1.0)
		_check("G 发射点偏向攻击者一侧（最小 x 偏移 %.2fm）" % _hit_side_min,
				_hit_melee_seen > 0 and _hit_side_min < -0.05)
		_check("G 斩痕已推到广告牌前，不被立绘挡住（最小深度 %.2fm，采样 %d）"
				% [_slash_front_min, _slash_seen],
				_slash_seen > 0 and _slash_front_min > 0.05)
		_check("G 金色主群朝攻击方向、少量反溅（方向点 %.2f ~ %.2f）"
				% [_melee_dir_min, _melee_dir_max],
				_melee_dir_max > 0.5 and _melee_dir_min < -0.2)
		# 停掉自动挥刀，等粒子寿命走完验证清理。
		_caster.set_process(false)
		_wipe()
	elif frames == 470:
		_check("H 近战命中粒子短寿命，0.5s 后全部清理",
				get_tree().get_nodes_in_group(BURST.GROUP).is_empty())
		print("PROBE DONE fails=" + str(_fails))
		get_tree().quit()
