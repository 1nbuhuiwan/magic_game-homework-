extends EnemyBase
## 魔兽：平时慢慢逼近，进入距离后停下来蓄力，然后直线冲撞。
##
## 蓄力时会明显变色，这是给玩家的预警 —— 也是它唯一的破绽。

enum State { APPROACH, WINDUP, CHARGE, RECOVER }

@export var charge_range: float = 6.0
@export var windup_time: float = 0.65
@export var charge_time: float = 0.85
@export var recover_time: float = 0.9
@export var charge_speed: float = 12.0

var _state: int = State.APPROACH
var _timer: float = 0.0
var _charge_direction: Vector3 = Vector3.ZERO


func _update_movement(delta: float) -> void:
	_timer -= delta
	var direction := direction_to_player()
	match _state:
		State.APPROACH:
			velocity.x = direction.x * move_speed
			velocity.z = direction.z * move_speed
			if distance_to_player() <= charge_range:
				_enter(State.WINDUP, windup_time)
		State.WINDUP:
			velocity.x = 0.0
			velocity.z = 0.0
			# 蓄力时抖动，看得见
			sprite.position.x = sin(_timer * 60.0) * 0.04
			if _timer <= 0.0:
				_charge_direction = direction
				_enter(State.CHARGE, charge_time)
		State.CHARGE:
			velocity.x = _charge_direction.x * charge_speed
			velocity.z = _charge_direction.z * charge_speed
			if _timer <= 0.0:
				_enter(State.RECOVER, recover_time)
		State.RECOVER:
			velocity.x = 0.0
			velocity.z = 0.0
			if _timer <= 0.0:
				_enter(State.APPROACH, 0.0)


func _enter(next: int, duration: float) -> void:
	_state = next
	_timer = duration
	sprite.position.x = 0.0
	var tint := Elements.tint(element)
	match next:
		State.WINDUP:
			# 蓄力：整体泛白，像在攒劲
			sprite.modulate = Color(2.0, 1.7, 1.4)
		State.CHARGE:
			sprite.modulate = Color(2.4, 0.9, 0.9)
		_:
			sprite.modulate = tint


## 蓄力和冲撞都算"正在攻击"，玩家这时闪避就能处决它。
func is_winding_up() -> bool:
	return _state == State.WINDUP or _state == State.CHARGE


## 被处决：从蓄力/冲撞里退出来，别放完处决动画又照原方向冲。
func _on_cancel_windup() -> void:
	_enter(State.RECOVER, recover_time * 0.6)


## 冲撞时撞到人就重击一下，然后继续冲。
func strike() -> void:
	GameState.damage_player(contact_damage * PlayerEffects.damage_taken_scale(element))
	PlayerEffects.apply_element_hit(element, impulse)
	EventBus.camera_shake_requested.emit(0.24, 0.2)
