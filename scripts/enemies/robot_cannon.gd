extends RobotElite
## 重炮机：远远吊着打，蓄力时核心外露。
##
## 杀法：不开炮时装甲减伤到 35%，**只有蓄力（核心亮起）那 0.85 秒**吃 220% 伤害。
## 所以别追着它乱打，看它要开炮了就贴上去打核心。
## 会在 8~11 米左右游走，太近会往后退。

@export var keep_distance: float = 10.0
@export var charge_time: float = 0.85
@export var shoot_cd: float = 3.0
@export var shell_scene: PackedScene
@export var shell_damage: float = 8.0
@export var shell_speed: float = 9.0
@export var shell_count: int = 3
@export var shell_spread_deg: float = 12.0
@export var muzzle_height: float = 1.15

var _state: String = "walk"
var _t: float = 0.0
var _cd: float = 1.2
var _aim: Vector3 = Vector3.FORWARD


func _ready() -> void:
	super()
	_cd = randf_range(0.8, 1.8)


## 不开炮时装甲在 → 只吃 35%；蓄力（核心暴露）→ 吃 220%。
func incoming_multiplier(_from_direction: Vector3) -> float:
	return 2.2 if _state == "charge" else 0.35


func special_anim() -> String:
	return "special" if _state == "charge" else ""


func is_winding_up() -> bool:
	return _state == "charge"


func _on_cancel_windup() -> void:
	if _state == "charge":
		_state = "walk"
		_t = 0.0
		_cd = shoot_cd * 0.7
		sprite.modulate = _sprite_tint()


func _update_movement(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		velocity = Vector3.ZERO
		return
	var d := direction_to_player()
	var dist := distance_to_player()
	if _state == "charge":
		velocity = Vector3.ZERO
		_t += delta
		# 蓄力中核心亮起来：越亮越"打得到"
		sprite.modulate = Color(1.0 + _t * 1.4, 0.9 + _t * 0.6, 0.8)
		if _t >= charge_time:
			sprite.modulate = _sprite_tint()
			_fire()
			_state = "walk"
			_t = 0.0
			_cd = shoot_cd
		return

	# 走位：保持 8~11 米
	velocity = Vector3.ZERO
	if dist > keep_distance + 1.0:
		velocity.x = d.x * move_speed
		velocity.z = d.z * move_speed
	elif dist < keep_distance - 2.0:
		velocity.x = -d.x * move_speed * 0.8
		velocity.z = -d.z * move_speed * 0.8
	_cd -= delta
	if _cd <= 0.0 and dist <= 20.0:
		_state = "charge"
		_t = 0.0
		_aim = d
		_play_anim("special")


func _fire() -> void:
	if shell_scene == null or player == null or not is_instance_valid(player):
		return
	var parent := get_tree().get_first_node_in_group("projectile_container")
	if parent == null:
		parent = get_tree().current_scene
	if parent == null:
		return
	var base_dir := direction_to_player()
	var origin := global_position + Vector3(0.0, muzzle_height, 0.0) + base_dir * 1.0
	var count := maxi(1, shell_count)
	for i in count:
		var a := deg_to_rad(shell_spread_deg) * (float(i) - float(count - 1) * 0.5)
		var dir := base_dir.rotated(Vector3.UP, a)
		var shell := shell_scene.instantiate()
		parent.add_child(shell)
		if shell is Node3D:
			(shell as Node3D).global_position = origin
		if shell.has_method("launch"):
			shell.launch(dir, shell_damage, 2.8, shell_speed, element, 3.0)
	EventBus.camera_shake_requested.emit(0.18, 0.12)
	_play_anim("attack")
