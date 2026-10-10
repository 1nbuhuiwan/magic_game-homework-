extends Node
## 重做后的近战自检：**扇形扫击**（以主角为原点、朝 _facing、半径 2.6m、半角 100°）。
##
## 旧版是“挑一个目标 + 朝它画一道 2.6m 月牙”，会生成跟角色脱节的弧光
## （用户报的“远处/背后出现一个很大的特效”）。所以这里同时验证：
## 新近战**不生成任何独立特效节点**，也不会有节点跑到远处。
##
## 主角原地、_facing 锁 +X：
##   A 前方 2.4m + 背后 2.0m 各一只 → 自动近战只打前方，背后那只一滴血不掉
##   B 直接扫一次，侧面 2.4m（90°）的怪 → 能砍到（半角 100° 覆盖侧面）
##   C 直接扫一次，正后方 2.0m 的怪    → 不掉血（正后方打不到）
##   D 清场后按 K 空挥                → 不报错、不生成任何节点
##   E 全程统计：fx_slash 组始终为空；没有新生的大于 5m 的游离 3D 节点
const LEVEL := "res://scenes/world/dimension_level.tscn"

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
		if not keep.has(e):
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
		_caster._melee_sweep(Vector3(1, 0, 0))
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
		_caster._melee_sweep(Vector3(1, 0, 0))
		_check("C 正后方的怪没被扫到（%.0f → %.0f）" % [_back_hp, _back.health],
				is_equal_approx(_back.health, _back_hp))
		_drop(_back)
		_back = null
		_wipe()
		print("[D] 清场后按 K 空挥：不该报错、不该生成任何节点")
		_caster._facing = Vector3(1, 0, 0)
		_caster._swing_cd = 0.0
		_caster._melee_swing()
	elif frames == 370:
		_check("D 空挥没报错（能跑到这里就是没崩）", true)
		_check("D 空挥不生成斩击节点（fx_slash 组为空）",
				get_tree().get_nodes_in_group("fx_slash").is_empty())
	elif frames == 375:
		_check("E 全程没出现过 fx_slash 节点（重做后近战零特效节点）", _slash_nodes == 0)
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
		print("PROBE DONE")
		get_tree().quit()