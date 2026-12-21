extends Area3D
## 敌人扔出来的东西（石头之类）。
##
## 和玩家的弹体是两套：这个只打玩家，命中后按属性推动数值。

@export var speed: float = 9.0
@export var damage: float = 7.0
@export var lifetime: float = 2.2
## 命中后往玩家的酸碱度推多少（喷酸怪的酸液用；0 = 普通石头）。
@export var acid_amount: float = 0.0

var direction: Vector3 = Vector3.FORWARD
var element: int = 0
var impulse: float = 0.0

var _remaining: float = 2.2


func launch(new_direction: Vector3, new_damage: float, new_lifetime: float,
		new_speed: float, new_element: int, new_impulse: float) -> void:
	direction = new_direction.normalized()
	damage = new_damage
	lifetime = new_lifetime
	_remaining = new_lifetime
	speed = new_speed
	element = new_element
	impulse = new_impulse


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if PlayerEffects.swimming:
		# 侧视海洋：方向向量和敌人 AI 同一套编码，竖直分量在 z（见 EnemyBase.direction_to_player）
		global_position += Vector3(direction.x, direction.z, 0.0) * speed * delta
	else:
		global_position += direction * speed * delta
	_remaining -= delta
	if _remaining <= 0.0:
		queue_free()


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		GameState.damage_player(damage * PlayerEffects.damage_taken_scale(element))
		PlayerEffects.apply_element_hit(element, impulse)
		EventBus.camera_shake_requested.emit(0.14, 0.14)
		if acid_amount > 0.0:
			HeroStats.apply_acid_hit(acid_amount)
	queue_free()
