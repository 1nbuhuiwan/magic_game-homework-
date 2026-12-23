extends EnemyBase
## 海洋大 BOSS「克苏鲁大章鱼」🐙（2026-12-21）。
##
## 三招，每招都有明显蓄势（闪避可处决）：
##   · 触手砸击 —— 记下玩家当前位置 → 0.8s 后那一块（半径 4.6m）被触手拍下
##   · 墨汁弹幕 —— 抬身蓄力 0.7s，朝玩家扇形喷 6 发墨水弹（暗属性）
##   · 深渊漩涡 —— 在玩家位置开一个 5.5m 的漩涡：持续 1s 往中心吸，结束时圈内掉血
## 半血二阶段：出手间隔更短、墨汁多两发、触手与漩涡范围更大。
##
## 它是水里唯一的例外：深海也去得（不会像普通怪那样被拦在浅海边界）。
## 侧视 3D 海洋：它直接在世界 X/Y 平面里游（x 水平、y 上下深度，z 恒 0）。

enum State { CHASE, TENTACLE_WARN, INK_CHARGE, WHIRL, RECOVER }

const INK_ELEMENT := Elements.Kind.DARK

@export var display_name: String = "克苏鲁大章鱼"
@export var tentacle_warn: float = 0.8
@export var tentacle_radius: float = 4.6
@export var tentacle_damage: float = 22.0
@export var ink_charge: float = 0.7
@export var ink_count: int = 5
@export var ink_spread_deg: float = 12.0
@export var ink_damage: float = 7.5
@export var ink_speed: float = 7.0
@export var ink_scene: PackedScene
@export var whirl_radius: float = 5.5
@export var whirl_time: float = 1.0
@export var whirl_damage: float = 18.0
@export var whirl_pull: float = 4.2
@export var recover_time: float = 1.0
@export var special_interval: float = 5.2
@export var phase_two_at: float = 0.5
@export var muzzle_height: float = 1.7

var _state: int = State.CHASE
var _timer: float = 0.0
var _special_cd: float = 2.6
var _target_pos: Vector3 = Vector3.ZERO
var _phase_two: bool = false
var _base_y: float = 0.0


func _ready() -> void:
	tint_sprite = false
	super()
	_base_y = position.y
	_special_cd = special_interval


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
	if not _phase_two and health <= max_health * phase_two_at:
		_enter_phase_two()
	var dir := _dir_xy()
	var dist := distance_to_player()
	match _state:
		State.CHASE:
			velocity.x = dir.x * move_speed
			velocity.y = dir.y * move_speed
			velocity.z = 0.0
			if _special_cd <= 0.0:
				_choose_special(dist)
		State.TENTACLE_WARN:
			velocity = Vector3.ZERO
			sprite.modulate = Color(1.5, 1.25, 1.9)
			if _timer <= 0.0:
				_tentacle_slam()
				_enter(State.RECOVER, recover_time, 0)
		State.INK_CHARGE:
			velocity = Vector3.ZERO
			sprite.modulate = Color(1.3, 1.1, 1.8)
			if _timer <= 0.0:
				_fire_ink()
				_enter(State.RECOVER, recover_time * 0.6, 0)
		State.WHIRL:
			velocity = Vector3.ZERO
			sprite.modulate = Color(1.2, 1.4, 2.0)
			_pull_player(delta)
			if _timer <= 0.0:
				_whirl_finish()
				_enter(State.RECOVER, recover_time * 0.8, 0)
		State.RECOVER:
			velocity = Vector3.ZERO
			if _timer <= 0.0:
				_enter(State.CHASE, 0.0, 0)

	_apply_gravity(delta)
	_apply_slow()
	move_and_slide()
	_update_facing()
	_update_contact_attack(delta)


## 朝玩家的方向（X/Y 平面，z 恒 0）。
func _dir_xy() -> Vector3:
	if player == null or not is_instance_valid(player):
		return Vector3.ZERO
	var off: Vector3 = player.global_position - global_position
	off.z = 0.0
	return off.normalized() if off.length() > 0.001 else Vector3.ZERO


func is_winding_up() -> bool:
	return _state == State.TENTACLE_WARN or _state == State.INK_CHARGE or _state == State.WHIRL


func cancel_windup() -> void:
	super.cancel_windup()
	sprite.modulate = _sprite_tint()
	_enter(State.RECOVER, recover_time * 0.6, 0)


func special_anim() -> String:
	match _state:
		State.TENTACLE_WARN:
			return "special_slam"
		State.INK_CHARGE, State.WHIRL:
			return "special"
	return ""


func _choose_special(dist: float) -> void:
	var roll := randf()
	if player != null and is_instance_valid(player):
		_target_pos = player.global_position
		_target_pos.z = 0.0
	else:
		_target_pos = global_position
	if dist <= 11.0 and roll < 0.55:
		SkillRing.spawn(_target_pos, tentacle_radius, Color(1.0, 0.55, 0.85))
		_enter(State.TENTACLE_WARN, tentacle_warn, 1)
	elif roll < 0.84 and dist <= 26.0:
		_enter(State.INK_CHARGE, ink_charge, 2)
	else:
		SkillRing.spawn(_target_pos, whirl_radius, Color(0.55, 0.85, 1.0))
		_enter(State.WHIRL, whirl_time, 3)


func _enter(next: int, duration: float, kind: int) -> void:
	_state = next
	_timer = duration
	if kind != 0:
		_special_cd = special_interval * (0.68 if _phase_two else 1.0)
	if next == State.CHASE or next == State.RECOVER:
		sprite.modulate = _sprite_tint()


func _tentacle_slam() -> void:
	EventBus.camera_shake_requested.emit(0.65, 0.3)
	SkillRing.spawn(_target_pos, tentacle_radius * 1.15, Color(1.0, 0.5, 0.8))
	if _player_within(tentacle_radius, _target_pos):
		_hit_player(tentacle_damage, 9.0)


func _fire_ink() -> void:
	if ink_scene == null or player == null or not is_instance_valid(player):
		return
	var parent := get_tree().get_first_node_in_group("projectile_container")
	if parent == null:
		parent = get_tree().current_scene
	if parent == null:
		return
	var base_dir := _dir_xy()
	if base_dir.length_squared() < 0.001:
		return
	var muzzle := Vector3(0.0, muzzle_height, 0.0)
	var origin := global_position + muzzle + base_dir * 1.4
	origin.z = 0.0
	var count := ink_count + (2 if _phase_two else 0)
	for i in count:
		var a := deg_to_rad(ink_spread_deg) * (float(i) - float(count - 1) * 0.5)
		# 扇形在 X/Y 平面里张开（绕 Z 轴）；方向按敌人弹体的游泳编码传：竖直分量放进 z
		var d := base_dir.rotated(Vector3.BACK, a)
		var shot := ink_scene.instantiate()
		parent.add_child(shot)
		if shot is Node3D:
			(shot as Node3D).global_position = origin
		if shot.has_method("launch"):
			shot.launch(Vector3(d.x, 0.0, d.y), ink_damage, 2.8, ink_speed, INK_ELEMENT, 3.0)
	EventBus.camera_shake_requested.emit(0.22, 0.16)


## 漩涡持续期间把圈里的玩家往中心拖（直接改位置，玩家自己的输入照常叠加）。
func _pull_player(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var p: Vector3 = player.global_position
	p.z = 0.0
	var off: Vector3 = _target_pos - p
	if off.length() > whirl_radius * 1.8 or off.length() < 0.3:
		return
	player.global_position += off.normalized() * whirl_pull * delta


func _whirl_finish() -> void:
	EventBus.camera_shake_requested.emit(0.45, 0.25)
	SkillRing.spawn(_target_pos, whirl_radius, Color(0.6, 0.9, 1.0))
	if _player_within(whirl_radius, _target_pos):
		_hit_player(whirl_damage, 6.0)


func _hit_player(amount: float, impulse: float) -> void:
	GameState.damage_player(amount * PlayerEffects.damage_taken_scale(element))
	PlayerEffects.apply_element_hit(element, impulse)


func _player_within(radius: float, at: Vector3) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var off: Vector3 = player.global_position - at
	off.z = 0.0
	return off.length() <= radius


func _enter_phase_two() -> void:
	_phase_two = true
	EventBus.camera_shake_requested.emit(0.4, 0.35)
	SkillRing.spawn(global_position, 6.0, Color(1.0, 0.4, 0.8))


func _die() -> void:
	EventBus.camera_shake_requested.emit(0.7, 0.45)
	super._die()
