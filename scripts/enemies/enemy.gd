extends CharacterBody3D
## 最基础的敌人：朝玩家走，贴上就打。
##
## 故意做得非常笨：先跑通"走位—挨打—反击—掉落经验"这条循环，
## 之后再派生出冲锋怪、远程怪、自爆怪。派生方式见 README。

@export_group("属性")
@export var element: Elements.Kind = Elements.Kind.NONE
## 每次命中推动玩家数值的基准量（推哪条、往哪个方向，由 element 决定）。
@export var temperature_impulse: float = 4.0

@export_group("移动")
@export var move_speed: float = 3.2
@export var gravity: float = 24.0

@export_group("战斗")
@export var max_health: float = 30.0
@export var contact_damage: float = 8.0
@export var attack_interval: float = 1.0
@export var attack_range: float = 1.15
@export var knockback_resistance: float = 0.5

@export_group("掉落")
@export var xp_reward: float = 4.0

@onready var sprite: Sprite3D = $Sprite

var health: float = 0.0

var _player: Node3D = null
var _attack_cooldown: float = 0.0
var _flash_tween: Tween = null


func _ready() -> void:
	health = max_health
	sprite.modulate = _base_tint()
	_player = get_tree().get_first_node_in_group("player") as Node3D


func _physics_process(delta: float) -> void:
	_apply_gravity(delta)
	_chase(delta)
	move_and_slide()
	_update_facing()


func take_damage(amount: float, from_direction: Vector3 = Vector3.ZERO,
		knockback: float = 2.5) -> void:
	if health <= 0.0:
		return
	health -= amount
	DamageNumber.spawn(get_tree().current_scene, global_position + Vector3.UP * 1.5, amount)
	_flash()

	var push := Vector3(from_direction.x, 0.0, from_direction.z)
	if push.length_squared() > 0.0001:
		velocity += push.normalized() * knockback * (1.0 - clampf(knockback_resistance, 0.0, 1.0))

	if health <= 0.0:
		_die()


func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta


func _chase(_delta: float) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		velocity.x = 0.0
		velocity.z = 0.0
		return

	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()

	if distance > attack_range:
		var direction := to_player.normalized() if distance > 0.001 else Vector3.ZERO
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_attack_cooldown -= _delta
		if _attack_cooldown <= 0.0:
			_attack_cooldown = attack_interval
			GameState.damage_player(contact_damage * PlayerEffects.damage_taken_scale(element))
			PlayerEffects.apply_element_hit(element, temperature_impulse)
			EventBus.camera_shake_requested.emit(0.12, 0.15)


func _update_facing() -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length_squared() > 0.04:
		sprite.flip_h = CameraUtil.faces_left(flat)


func _flash() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	sprite.modulate = Color(2.2, 0.7, 0.7)
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "modulate", _base_tint(), 0.14)


## 属性用颜色标出来，玩家不用查表也知道这只怪在推哪一边。
func _base_tint() -> Color:
	return Elements.tint(element)


func _die() -> void:
	EventBus.enemy_died.emit(self, global_position)
	GameState.add_xp(xp_reward)
	queue_free()
