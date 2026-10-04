extends EnemyBase
## 史莱姆：一跳一跳地挪过来。
##
## 跳跃是一段短冲刺 + 一段落地停顿，平均速度很慢，
## 但跳的那一下会突然贴脸 —— 比匀速走过来难躲。

const HOP_TIME := 0.40
const REST_TIME := 0.62
const HOP_SPEED := 8.0
const HOP_HEIGHT := 0.34

var _timer: float = 0.0
var _hopping: bool = false
var _sprite_base_y: float = 0.0


func _ready() -> void:
	super()
	# 休息时间随机一点，一群史莱姆才不会像广播体操。
	_timer = randf_range(0.0, REST_TIME)
	_sprite_base_y = sprite.position.y


func _update_movement(delta: float) -> void:
	var direction := direction_to_player()
	_timer -= delta

	if _hopping:
		velocity.x = direction.x * HOP_SPEED
		velocity.z = direction.z * HOP_SPEED
		if _timer <= 0.0:
			_hopping = false
			_timer = REST_TIME
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		# 只有离得远才起跳，贴脸的时候老实待着挨打。
		if _timer <= 0.0 and distance_to_player() > attack_range:
			_hopping = true
			_timer = HOP_TIME

	_update_hop_arc()


## 用精灵的竖直偏移画跳跃弧线。
## 广告牌会把节点缩放丢掉，所以压扁拉伸做不了，只能用位移。
func _update_hop_arc() -> void:
	var arc := 0.0
	if _hopping:
		var progress := 1.0 - clampf(_timer / HOP_TIME, 0.0, 1.0)
		arc = sin(progress * PI) * HOP_HEIGHT
	sprite.position.y = _sprite_base_y + arc
