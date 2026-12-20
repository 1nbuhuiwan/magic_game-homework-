extends EnemyBase
class_name RobotElite
## 沙漠机器人精英（和森林护法同一档）：有专属招式，不靠贴身蹭伤。
##
## 子类要实现的三个点：
##   · `_update_movement(delta)`  走位与招式状态机
##   · `incoming_multiplier(dir)` 这一击吃多少倍伤害（正面盾 / 蓄力核心 / 过热宕机…）；
##     `dir` 是「从攻击者指向机器人」的方向（和 EnemyBase.take_damage 一致）
##   · `special_anim()`           蓄势时播哪个动作（attack / special_slam / special）
## 立绘自带配色，不乘元素色。

@export var display_name: String = "机器人"


func _ready() -> void:
	tint_sprite = false
	super()
	add_to_group("elite")
	_play_anim("spawn")


## 精英只靠招式打人，贴身蹭到不掉血（和护法一致）。
func _update_contact_attack(_delta: float) -> void:
	pass


## 默认 1 倍；子类覆盖。
func incoming_multiplier(_from_direction: Vector3) -> float:
	return 1.0


func take_damage(amount: float, from_direction: Vector3 = Vector3.ZERO,
		knockback: float = 2.5, hit_color: Variant = null) -> void:
	if health <= 0.0 or amount <= 0.0:
		return
	var mult := incoming_multiplier(from_direction)
	# 减伤的命中也不该被推得老远
	var kb := knockback * (0.25 if mult < 0.75 else 1.0)
	super.take_damage(amount * mult, from_direction, kb, hit_color)


## 机器人始终面朝玩家（立绘朝右，向左由 flip_h 翻）。
func _update_facing() -> void:
	if player == null or not is_instance_valid(player):
		return
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	if to_player.length_squared() > 0.01:
		sprite.flip_h = CameraUtil.faces_left(to_player)


func facing_dir() -> Vector3:
	if player == null or not is_instance_valid(player):
		return Vector3.FORWARD
	return direction_to_player()


## 打到玩家（统一走元素抗性那条路）。
func _hit_player(amount: float, impulse: float) -> void:
	GameState.damage_player(amount * PlayerEffects.damage_taken_scale(element))
	PlayerEffects.apply_element_hit(element, impulse)


## 玩家在不在半径里（只算水平距离）。
func _player_within(radius: float) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var off: Vector3 = player.global_position - global_position
	off.y = 0.0
	return off.length() <= radius
