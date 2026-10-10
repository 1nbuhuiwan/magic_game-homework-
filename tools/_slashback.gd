extends Node
## Repro: "big crescent appears BEHIND the player" (desert dimension / skeleton hero).
## A: player pinned at origin facing +X; BEHIND mob 2.0m + FRONT mob 2.4m, both in reach.
##    The auto melee must swing FRONT. Before the fix it picked the nearest (BEHIND).
## B: only the BEHIND mob left -> manual K must still hit it (nearest fallback).
## C: no enemies -> manual K whiffs toward facing, no crash.
const LEVEL := "res://scenes/world/dimension_level.tscn"

var frames := 0
var _player: Node3D
var _caster: Node
var _behind: Node3D
var _front: Node3D
var _seen := {}
var _a_total := 0
var _a_front := 0
var _a_back := 0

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

func _spawn_enemy(at: Vector3) -> Node3D:
	var e: Node3D = load("res://scenes/enemies/slime.tscn").instantiate()
	get_tree().current_scene.add_child(e)
	e.global_position = at
	e.health = 99999.0
	e.set("move_speed", 0.0)
	e.set("contact_damage", 0.0)
	e.set("attack_interval", 999.0)
	e.set("knockback_resistance", 1.0)
	return e

func _clear_enemies(keep: Array = []) -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		if not keep.has(e):
			e.queue_free()

func _pin() -> void:
	_player.global_position = Vector3.ZERO
	if is_instance_valid(_behind):
		_behind.global_position = Vector3(-2.0, 0, 0)
	if is_instance_valid(_front):
		_front.global_position = Vector3(2.4, 0, 0)
func _arc_dir(n: Node) -> Vector3:
	var a: float = n._dir_angle
	return Vector3(-sin(a), 0.0, -cos(a)).normalized()

func _scan() -> void:
	for n in get_tree().get_nodes_in_group("fx_slash"):
		var id: int = n.get_instance_id()
		if _seen.has(id):
			continue
		_seen[id] = true
		var dx := _arc_dir(n).dot(Vector3.RIGHT)
		_a_total += 1
		if dx > 0.5:
			_a_front += 1
		elif dx < -0.5:
			_a_back += 1
		print("   arc %6.1f deg | dir.x %+0.2f -> %s" % [
			rad_to_deg(n._dir_angle), dx,
			("FRONT" if dx > 0.5 else ("BEHIND" if dx < -0.5 else "SIDE"))])

func _arc_towards(target: Node3D) -> bool:
	for n in get_tree().get_nodes_in_group("fx_slash"):
		var to := target.global_position - _player.global_position
		to.y = 0.0
		if to.length() > 0.001 and _arc_dir(n).dot(to.normalized()) > 0.7:
			return true
	return false

func _arc_towards_facing() -> bool:
	for n in get_tree().get_nodes_in_group("fx_slash"):
		if _arc_dir(n).dot(_caster._facing) > 0.7:
			return true
	return false

func _process(_d: float) -> void:
	frames += 1
	if frames == 25:
		_clear_enemies()
	elif frames == 40:
		_player = get_tree().get_first_node_in_group("player") as Node3D
		_caster = _player.get_node("SpellCaster")
		_behind = _spawn_enemy(Vector3(-2.0, 0, 0))
		_front = _spawn_enemy(Vector3(2.4, 0, 0))
		print("[A] facing +X; behind 2.0m + front 2.4m, both in melee reach")
	elif frames > 40 and frames <= 200:
		_clear_enemies([_behind, _front])
		_pin()
		_caster._facing = Vector3(1, 0, 0)
		if frames == 50:
			_seen.clear()
			_a_total = 0
			_a_front = 0
			_a_back = 0
		elif frames > 50:
			_scan()

	elif frames == 205:
		print("[A] total=%d front=%d behind=%d" % [_a_total, _a_front, _a_back])
		_check("A auto-melee swings FRONT (not behind)", _a_total > 0 and _a_back == 0 and _a_front == _a_total)
		_clear_enemies([_behind])
		_seen.clear()
	elif frames == 206:
		_caster._facing = Vector3(1, 0, 0)
		_caster._swing_cd = 0.0
		_caster._melee_swing()
	elif frames == 207:
		_check("B only a mob BEHIND: K whiffs toward facing (never behind)", _arc_towards_facing() and not _arc_towards(_behind))
		_clear_enemies()
	elif frames == 209:
		_caster._facing = Vector3(1, 0, 0)
		_caster._swing_cd = 0.0
		_caster._melee_swing()
	elif frames == 210:
		_check("C no enemies: K whiffs toward facing, no crash", _arc_towards_facing())
	elif frames == 213:
		_behind = _spawn_enemy(Vector3(-2.0, 0, 0))
		_seen.clear()
		_a_total = 0
		_a_front = 0
		_a_back = 0
		print("[D] only a mob 2.0m BEHIND, facing +X: auto melee must NOT arc behind")
	elif frames > 213 and frames <= 270:
		_clear_enemies([_behind])
		_pin()
		_caster._facing = Vector3(1, 0, 0)
		if frames > 218:
			_scan()
	elif frames == 275:
		print("[D] total=%d front=%d behind=%d" % [_a_total, _a_front, _a_back])
		for e2 in get_tree().get_nodes_in_group("enemy"):
			var o: Vector3 = e2.global_position - _player.global_position
			print("      enemy at (%+.2f,%+.2f)" % [o.x, o.z])
		_check("D auto attack never arcs BEHIND (ranged handles it)", _a_back == 0)
		print("PROBE DONE")
		get_tree().quit()
