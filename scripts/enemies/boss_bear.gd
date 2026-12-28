extends EnemyBase
## 第一关 BOSS：森林巨熊。
##
## 三种攻击：
##   踏地 —— 跳起来砸下，落点范围伤害（范围 4.5）
##   近战 —— 贴身撕咬（沿用基类的接触攻击）
##   狮吼 —— 站起来咆哮，身周范围伤害 + 强力击退（范围 7.5）
##
## 两种大招都有明显的蓄势（泛白 + 抖动），那就是玩家的处决窗口。

enum State { CHASE, SLAM_RISE, SLAM_FALL, ROAR, RECOVER }

@export var slam_range: float = 7.0
@export var slam_damage: float = 26.0
@export var slam_radius: float = 4.5
@export var slam_rise_time: float = 0.55
@export var slam_fall_time: float = 0.22

@export var roar_range: float = 9.0
@export var roar_damage: float = 20.0
@export var roar_radius: float = 7.5
@export var roar_windup: float = 0.7
@export var roar_knockback: float = 12.0

@export var recover_time: float = 1.1
@export var special_interval: float = 4.5

var _state: int = State.CHASE
var _timer: float = 0.0
var _special_cd: float = 3.0
var _base_y: float = 0.0
var _chosen: int = 0


func _ready() -> void:
	super()
	_base_y = position.y
	_special_cd = special_interval


func _physics_process(delta: float) -> void:
	if _dead:
		return
	if _retreating:
		super._physics_process(delta)
		return
	# 基类这两件事不能丢：限时减速 tick（否则泥沼对 BOSS 无效）、
	# 玩家节点失效时重查（否则读档/重建玩家后 BOSS 永久僵直）——审查 M10。
	_tick_slow(delta)
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D
	_special_cd = maxf(0.0, _special_cd - delta)
	_timer -= delta
	var dir := direction_to_player()
	var dist := distance_to_player()

	match _state:
		State.CHASE:
			velocity.x = dir.x * move_speed
			velocity.z = dir.z * move_speed
			if _special_cd <= 0.0:
				_choose_special(dist)
		State.SLAM_RISE:
			velocity.x = 0.0
			velocity.z = 0.0
			# 跳起来：整体抬高
			var t := 1.0 - clampf(_timer / slam_rise_time, 0.0, 1.0)
			position.y = _base_y + sin(t * PI * 0.5) * 2.2
			sprite.modulate = Color(2.4, 1.8, 1.3)
			if _timer <= 0.0:
				_enter(State.SLAM_FALL, slam_fall_time, 1)
		State.SLAM_FALL:
			velocity.x = dir.x * move_speed * 1.5
			velocity.z = dir.z * move_speed * 1.5
			var t2 := 1.0 - clampf(_timer / slam_fall_time, 0.0, 1.0)
			position.y = _base_y + (1.0 - t2) * 2.2
			if _timer <= 0.0:
				position.y = _base_y
				_slam_impact()
				_enter(State.RECOVER, recover_time, 0)
		State.ROAR:
			velocity.x = 0.0
			velocity.z = 0.0
			sprite.modulate = Color(2.6, 1.6, 1.1)
			sprite.position.x = sin(_timer * 70.0) * 0.05
			if _timer <= 0.0:
				sprite.position.x = 0.0
				_roar_blast()
				_enter(State.RECOVER, recover_time, 0)
		State.RECOVER:
			velocity.x = 0.0
			velocity.z = 0.0
			if _timer <= 0.0:
				_enter(State.CHASE, 0.0, 0)

	_apply_gravity(delta)
	_apply_slow()
	move_and_slide()
	_update_facing()
	_update_contact_attack(delta)


func is_winding_up() -> bool:
	# 起跳和咆哮的蓄势都算"正在攻击"，这时候闪避可以处决
	return _state == State.SLAM_RISE or _state == State.ROAR


func cancel_windup() -> void:
	# 先走基类：清 _winding_up（贴身攻击的蓄力条不能再走完）
	super.cancel_windup()
	position.y = _base_y
	sprite.modulate = Elements.tint(element)
	_enter(State.RECOVER, recover_time * 0.6, 0)


## 两个大招都在射程内时随机挑一个，都是远程才只有狮吼。
## 之前写成"先判砸地"，结果熊一贴近就永远只会砸地，狮吼根本见不到。
func _choose_special(dist: float) -> void:
	var can_slam := dist < slam_range
	var can_roar := dist < roar_range
	if can_slam and can_roar:
		# 近距离偏向砸地，但总给狮吼留三成
		if randf() < 0.7:
			_enter(State.SLAM_RISE, slam_rise_time, 1)
		else:
			_enter(State.ROAR, roar_windup, 2)
	elif can_slam:
		_enter(State.SLAM_RISE, slam_rise_time, 1)
	elif can_roar:
		_enter(State.ROAR, roar_windup, 2)


func _enter(next: int, duration: float, kind: int) -> void:
	_state = next
	_timer = duration
	if kind != 0:
		_special_cd = special_interval
	if next == State.CHASE:
		position.y = _base_y
		sprite.modulate = Elements.tint(element)


## 砸地：落点周围的范围伤害
func _slam_impact() -> void:
	EventBus.camera_shake_requested.emit(0.7, 0.35)
	SkillRing.spawn(global_position, slam_radius, Color(1.0, 0.75, 0.45))
	var p := player
	if is_instance_valid(p) and global_position.distance_to(p.global_position) <= slam_radius:
		GameState.damage_player(slam_damage * PlayerEffects.damage_taken_scale(element))
		PlayerEffects.apply_element_hit(element, impulse * 2.0)


## 狮吼：范围伤害 + 强力击退
func _roar_blast() -> void:
	EventBus.camera_shake_requested.emit(0.9, 0.45)
	SkillRing.spawn(global_position, roar_radius, Color(1.0, 0.92, 0.6))
	SkillRing.spawn(global_position, roar_radius * 0.6, Color(1.0, 0.85, 0.5))
	var p := player
	if not is_instance_valid(p):
		return
	var off := p.global_position - global_position
	off.y = 0.0
	if off.length() > roar_radius:
		return
	GameState.damage_player(roar_damage * PlayerEffects.damage_taken_scale(element))
	PlayerEffects.apply_element_hit(element, impulse * 2.5)
	# 把玩家往外推
	var push := off.normalized() if off.length() > 0.01 else Vector3.FORWARD
	var body := p as CharacterBody3D
	if body != null:
		body.velocity += push * roar_knockback


## 大招优先：SLAM 两段用 slam 条，ROAR 用 roar 条（没有 roar 时基类回退 attack）。
func special_anim() -> String:
	match _state:
		State.SLAM_RISE, State.SLAM_FALL:
			return "special_slam"
		State.ROAR:
			return "special_roar"
	return ""
