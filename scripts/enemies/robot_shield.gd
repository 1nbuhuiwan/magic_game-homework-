extends RobotElite
## 盾卫「铁壁」：正面举盾吞掉 75% 伤害，必须绕到侧面 / 背后打。
##
## 它转身很慢（1.6 rad/s），所以贴着它转一圈就能绕到背后；
## 它每 5 秒蓄力盾撞一次，撞完盾落下 1.6 秒——那段时间正面也照单全收。
## 玩家闪避它的盾撞（is_winding_up 期间）还能处决，处决是从背后打，正好克它。

@export var turn_speed: float = 1.6
@export var shield_mult: float = 0.25
@export var bash_windup: float = 0.65
@export var bash_damage: float = 24.0
@export var bash_speed: float = 15.0
@export var bash_time: float = 0.42
@export var bash_recover: float = 1.6
@export var bash_cd: float = 5.0

var _facing: float = 0.0
var _state: String = "walk"
var _t: float = 0.0
var _attack_cd: float = 2.5
var _dash_dir: Vector3 = Vector3.ZERO
var _dash_hit: bool = false


func _ready() -> void:
	super()
	_facing = _angle_to_player()
	_attack_cd = bash_cd * 0.7


func _angle_to_player() -> float:
	var d := facing_dir()
	return atan2(d.x, d.z)


func _facing_vec() -> Vector3:
	return Vector3(sin(_facing), 0.0, cos(_facing))


## 这一击从哪来：攻击方在正面 → 75% 免伤；侧背 / 硬直期间全额。
func incoming_multiplier(from_direction: Vector3) -> float:
	if _state == "recover":
		return 1.0
	var d := Vector3(from_direction.x, 0.0, from_direction.z)
	if d.length_squared() < 0.0001:
		return 1.0
	# dir 是攻击者→机器人，所以攻击者相对机器人的方向是 -dir
	var to_attacker := -d.normalized()
	return shield_mult if to_attacker.dot(_facing_vec()) > 0.15 else 1.0


func is_winding_up() -> bool:
	return _state == "windup"


func _on_cancel_windup() -> void:
	if _state == "windup" or _state == "dash":
		_enter_recover()


func special_anim() -> String:
	return "special_slam" if _state == "windup" or _state == "dash" else ""


func _update_movement(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		velocity = Vector3.ZERO
		return
	# 转身（慢）：追着玩家转，玩家跑得快就能绕到背后
	_facing = rotate_toward(_facing, _angle_to_player(), turn_speed * delta)
	match _state:
		"walk":
			var d := facing_dir()
			var dist := distance_to_player()
			if dist > 2.6:
				velocity.x = d.x * move_speed
				velocity.z = d.z * move_speed
			else:
				velocity.x = 0.0
				velocity.z = 0.0
			_attack_cd -= delta
			if _attack_cd <= 0.0 and dist <= 9.0:
				_state = "windup"
				_t = 0.0
				_dash_hit = false
				_play_anim("special_slam")
		"windup":
			velocity.x = 0.0
			velocity.z = 0.0
			_t += delta
			sprite.modulate = Color(2.4, 1.9, 1.3)
			if _t >= bash_windup:
				sprite.modulate = _sprite_tint()
				_dash_dir = facing_dir()
				_state = "dash"
				_t = 0.0
				_play_anim("special_slam")
		"dash":
			velocity.x = _dash_dir.x * bash_speed
			velocity.z = _dash_dir.z * bash_speed
			_t += delta
			if not _dash_hit and player != null and is_instance_valid(player):
				var off: Vector3 = player.global_position - global_position
				off.y = 0.0
				if off.length() <= 2.2:
					_dash_hit = true
					_hit_player(bash_damage, 9.0)
					EventBus.camera_shake_requested.emit(0.3, 0.2)
			if _t >= bash_time:
				_enter_recover()
		"recover":
			velocity.x = 0.0
			velocity.z = 0.0
			_t += delta
			# 盾落了：立绘压暗一点表示"可以打"
			sprite.modulate = Color(0.72, 0.74, 0.78)
			if _t >= bash_recover:
				sprite.modulate = _sprite_tint()
				_state = "walk"
				_attack_cd = bash_cd


func _enter_recover() -> void:
	_state = "recover"
	_t = 0.0
	_dash_hit = false
	_play_anim("idle")


func _die() -> void:
	EventBus.camera_shake_requested.emit(0.3, 0.25)
	super._die()
