extends RobotElite
## 刀锋机「割裂」：蓄力后直线冲刺斩，冲完过热宕机。
##
## 杀法：冲刺前有 0.6 秒蓄势（闪避就是处决），冲刺结束后过热 1.5 秒吃 240% 伤害。
## 平时吃 100%。追得快（4.2 m/s），它冲完就是你反打的时候。

@export var dash_range: float = 13.0
@export var dash_windup: float = 0.6
@export var dash_speed: float = 19.0
@export var dash_time: float = 0.55
@export var dash_damage: float = 19.0
@export var overheat_time: float = 1.5
@export var charge_cd: float = 4.0

var _state: String = "walk"
var _t: float = 0.0
var _cd: float = 1.8
var _dash_dir: Vector3 = Vector3.FORWARD
var _dash_hit: bool = false


func _ready() -> void:
	super()
	_cd = randf_range(1.0, 2.2)


func incoming_multiplier(_from_direction: Vector3) -> float:
	return 2.4 if _state == "overheat" else 1.0


func special_anim() -> String:
	match _state:
		"windup":
			return "special_slam"
		"dash":
			return "attack"
		"overheat":
			return "special"
	return ""


func is_winding_up() -> bool:
	return _state == "windup"


func _on_cancel_windup() -> void:
	if _state == "windup":
		_enter_overheat()


func _update_movement(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		velocity = Vector3.ZERO
		return
	var d := facing_dir()
	var dist := distance_to_player()
	match _state:
		"walk":
			if dist > 2.2:
				velocity.x = d.x * move_speed
				velocity.z = d.z * move_speed
			else:
				velocity.x = 0.0
				velocity.z = 0.0
			_cd -= delta
			if _cd <= 0.0 and dist <= 16.0:
				_state = "windup"
				_t = 0.0
				_dash_hit = false
				sprite.modulate = Color(2.4, 1.6, 1.2)
				_play_anim("special_slam")
		"windup":
			velocity = Vector3.ZERO
			_t += delta
			if _t >= dash_windup:
				sprite.modulate = _sprite_tint()
				_dash_dir = d
				_state = "dash"
				_t = 0.0
				_play_anim("attack")
		"dash":
			velocity.x = _dash_dir.x * dash_speed
			velocity.z = _dash_dir.z * dash_speed
			_t += delta
			var off: Vector3 = player.global_position - global_position
			off.y = 0.0
			if not _dash_hit and off.length() <= 2.0:
				_dash_hit = true
				_hit_player(dash_damage, 7.0)
				EventBus.camera_shake_requested.emit(0.3, 0.2)
			if _t >= dash_time or global_position.distance_to(player.global_position) > dash_range:
				_enter_overheat()
		"overheat":
			velocity = Vector3.ZERO
			_t += delta
			sprite.modulate = Color(0.65, 0.55, 0.55)
			if _t >= overheat_time:
				sprite.modulate = _sprite_tint()
				_state = "walk"
				_t = 0.0
				_cd = charge_cd


func _enter_overheat() -> void:
	_state = "overheat"
	_t = 0.0
	_dash_hit = false
	_play_anim("idle")


func _die() -> void:
	EventBus.camera_shake_requested.emit(0.25, 0.2)
	super._die()
