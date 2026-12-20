extends EnemyBase
## 沙漠大 BOSS「铁骸巨像」：三分钟结束时登场的大机器人。
##
## 三招：
##   重踏 —— 预警后砸地，半径 5 米的范围伤害（贴近时常用）
##   炮幕 —— 抬炮蓄力，扇形打出一串重炮炮弹（中距离常用）
##   冲锋 —— 蓄力后直线冲过来（远距离常用）
## 每招都有明显蓄势（泛白/闪烁）；蓄势时闪避可以处决。
## 半血后进入二阶段：间隔更短、炮幕多两发、重踏范围更大。

enum State { CHASE, SLAM_RISE, BARRAGE_CHARGE, CHARGE_WINDUP, CHARGE, RECOVER }

@export var display_name: String = "铁骸巨像"
@export var slam_range: float = 8.5
@export var slam_damage: float = 28.0
@export var slam_radius: float = 5.0
@export var slam_windup: float = 0.7

@export var barrage_range: float = 26.0
@export var barrage_charge: float = 0.7
@export var barrage_damage: float = 9.0
@export var barrage_count: int = 5
@export var barrage_spread_deg: float = 11.0
@export var shell_scene: PackedScene
@export var shell_speed: float = 8.5
@export var muzzle_height: float = 1.9

@export var charge_windup: float = 0.7
@export var charge_speed: float = 18.0
@export var charge_time: float = 0.65
@export var charge_damage: float = 30.0

@export var recover_time: float = 1.1
@export var special_interval: float = 4.2
@export var phase_two_at: float = 0.5

var _state: int = State.CHASE
var _timer: float = 0.0
var _special_cd: float = 2.8
var _base_y: float = 0.0
var _dash_dir: Vector3 = Vector3.FORWARD
var _dash_hit: bool = false
var _phase_two: bool = false
var _tint: Color = Color(1.0, 0.85, 0.75)


func _ready() -> void:
	tint_sprite = false
	super()
	_base_y = position.y
	_special_cd = special_interval


func _update_facing() -> void:
	if player == null or not is_instance_valid(player):
		return
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	if to_player.length_squared() > 0.01:
		sprite.flip_h = CameraUtil.faces_left(to_player)


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if _retreating:
		super._physics_process(delta)
		return
	_tick_slow(delta)
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D
	_special_cd = maxf(0.0, _special_cd - delta)
	_timer -= delta
	var dir := direction_to_player()
	var dist := distance_to_player()

	if not _phase_two and health <= max_health * phase_two_at:
		_enter_phase_two()

	match _state:
		State.CHASE:
			velocity.x = dir.x * move_speed
			velocity.z = dir.z * move_speed
			if _special_cd <= 0.0:
				_choose_special(dist)
		State.SLAM_RISE:
			velocity = Vector3.ZERO
			sprite.modulate = Color(2.4, 1.8, 1.3)
			if _timer <= 0.0:
				_slam_impact()
				_enter(State.RECOVER, recover_time, 0)
		State.BARRAGE_CHARGE:
			velocity = Vector3.ZERO
			sprite.modulate = Color(1.8, 1.3, 1.0)
			if _timer <= 0.0:
				_fire_barrage()
				_enter(State.RECOVER, recover_time * 0.6, 0)
		State.CHARGE_WINDUP:
			velocity = Vector3.ZERO
			sprite.modulate = Color(2.0, 1.7, 1.2)
			_dash_dir = dir
			if _timer <= 0.0:
				_dash_hit = false
				_enter(State.CHARGE, charge_time, 0)
		State.CHARGE:
			velocity.x = _dash_dir.x * charge_speed * (1.15 if _phase_two else 1.0)
			velocity.z = _dash_dir.z * charge_speed * (1.15 if _phase_two else 1.0)
			if not _dash_hit and dist <= 2.6:
				_dash_hit = true
				_hit_player(charge_damage, 10.0)
				EventBus.camera_shake_requested.emit(0.45, 0.3)
			if _timer <= 0.0:
				_enter(State.RECOVER, recover_time * 1.2, 0)
		State.RECOVER:
			velocity = Vector3.ZERO
			if _timer <= 0.0:
				_enter(State.CHASE, 0.0, 0)

	_apply_gravity(delta)
	_apply_slow()
	move_and_slide()
	_update_facing()
	_update_contact_attack(delta)


func is_winding_up() -> bool:
	return _state == State.SLAM_RISE or _state == State.BARRAGE_CHARGE \
			or _state == State.CHARGE_WINDUP


func cancel_windup() -> void:
	super.cancel_windup()
	sprite.modulate = _sprite_tint()
	_enter(State.RECOVER, recover_time * 0.6, 0)


func special_anim() -> String:
	match _state:
		State.SLAM_RISE, State.CHARGE_WINDUP:
			return "special_slam"
		State.BARRAGE_CHARGE, State.CHARGE:
			return "special"
	return ""


func _choose_special(dist: float) -> void:
	var roll := randf()
	if dist <= slam_range and roll < 0.6:
		_enter(State.SLAM_RISE, slam_windup, 1)
	elif roll < 0.82 and dist <= barrage_range:
		_enter(State.BARRAGE_CHARGE, barrage_charge, 2)
	elif dist <= 24.0:
		_enter(State.CHARGE_WINDUP, charge_windup, 3)
	else:
		_enter(State.BARRAGE_CHARGE, barrage_charge, 2)


func _enter(next: int, duration: float, kind: int) -> void:
	_state = next
	_timer = duration
	if kind != 0:
		_special_cd = special_interval * (0.68 if _phase_two else 1.0)
	if next == State.CHASE:
		sprite.modulate = _sprite_tint()


func _slam_impact() -> void:
	EventBus.camera_shake_requested.emit(0.7, 0.35)
	SkillRing.spawn(global_position, slam_radius, Color(1.0, 0.55, 0.35))
	if _player_within(slam_radius):
		_hit_player(slam_damage, 9.0)


func _fire_barrage() -> void:
	if shell_scene == null or player == null or not is_instance_valid(player):
		return
	var parent := get_tree().get_first_node_in_group("projectile_container")
	if parent == null:
		parent = get_tree().current_scene
	if parent == null:
		return
	var base_dir := direction_to_player()
	var origin := global_position + Vector3(0.0, muzzle_height, 0.0) + base_dir * 1.2
	var count := barrage_count + (2 if _phase_two else 0)
	for i in count:
		var a := deg_to_rad(barrage_spread_deg) * (float(i) - float(count - 1) * 0.5)
		var dir := base_dir.rotated(Vector3.UP, a)
		var shell := shell_scene.instantiate()
		parent.add_child(shell)
		if shell is Node3D:
			(shell as Node3D).global_position = origin
		if shell.has_method("launch"):
			shell.launch(dir, barrage_damage, 3.0, shell_speed, element, 3.0)
	EventBus.camera_shake_requested.emit(0.25, 0.16)


func _hit_player(amount: float, impulse: float) -> void:
	GameState.damage_player(amount * PlayerEffects.damage_taken_scale(element))
	PlayerEffects.apply_element_hit(element, impulse)


func _player_within(radius: float) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var off: Vector3 = player.global_position - global_position
	off.y = 0.0
	return off.length() <= radius


func _enter_phase_two() -> void:
	_phase_two = true
	_tint = Color(1.0, 0.6, 0.5)
	sprite.modulate = Color(1.3, 0.95, 0.9)
	EventBus.camera_shake_requested.emit(0.35, 0.35)
	SkillRing.spawn(global_position, slam_radius, Color(1.0, 0.4, 0.3))


func _die() -> void:
	EventBus.camera_shake_requested.emit(0.6, 0.4)
	super._die()
