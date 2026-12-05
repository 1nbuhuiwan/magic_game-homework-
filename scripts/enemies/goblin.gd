extends EnemyBase
## 哥布林：保持距离，朝玩家扔石头。
##
## 和史莱姆、魔兽完全不同的威胁方式：它不靠近，
## 所以玩家必须主动过去处理，不能一直绕圈跑。

@export var keep_distance: float = 5.5
@export var retreat_speed: float = 3.6
@export var throw_interval: float = 1.8
@export var throw_damage: float = 7.0
@export var rock_scene: PackedScene
@export var muzzle_height: float = 0.9

var _throw_cooldown: float = 0.0
var _throw_windup: float = 0.0


func _ready() -> void:
	super()
	# 石头是哥布林的输出，不走 contact_damage，得自己按强度放大一次。
	throw_damage *= power_scale
	_throw_cooldown = randf_range(0.4, throw_interval)


func _update_movement(delta: float) -> void:
	var direction := direction_to_player()
	var distance := distance_to_player()
	if distance > keep_distance + 0.6:
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	elif distance < keep_distance - 0.6:
		velocity.x = -direction.x * retreat_speed
		velocity.z = -direction.z * retreat_speed
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	if _throw_windup > 0.0:
		_throw_windup -= delta
		sprite.modulate = Color(2.4, 1.7, 1.2)
		if _throw_windup <= 0.0:
			sprite.modulate = Elements.tint(element)
			_throw(direction)
		return
	_throw_cooldown -= delta
	if _throw_cooldown <= 0.0 and distance <= keep_distance + 4.0:
		_throw_cooldown = throw_interval
		_throw_windup = 0.4


func is_winding_up() -> bool:
	return _throw_windup > 0.0


## 被处决：投掷计时清零，不能"处决完下一帧照样扔石头"。
func _on_cancel_windup() -> void:
	_throw_windup = 0.0


func _throw(direction: Vector3) -> void:
	if rock_scene == null:
		return
	var rock := rock_scene.instantiate()
	var parent := get_tree().get_first_node_in_group("projectile_container")
	if parent == null:
		parent = get_tree().current_scene
	if parent == null:
		return
	parent.add_child(rock)
	if rock is Node3D:
		(rock as Node3D).global_position = global_position + Vector3.UP * muzzle_height
	if rock.has_method("launch"):
		rock.launch(direction, throw_damage, 2.2, 9.0, element, impulse)
