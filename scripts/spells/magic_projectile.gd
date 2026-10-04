extends Area3D
## 法术弹体：直线飞行，撞到敌人或超时后消失。
##
## 碰撞只查 Enemy 层（layer 3），所以不会误伤玩家。
## 速度很快时可能穿过敌人，正式版把 Area3D 换成射线检测更保险。

@export var speed: float = 18.0
@export var damage: float = 10.0
@export var lifetime: float = 2.0
@export var knockback: float = 2.5

var direction: Vector3 = Vector3.FORWARD

var _remaining: float = 2.0

@onready var sprite: Sprite3D = $Sprite


func _ready() -> void:
	body_entered.connect(_on_body_entered)


## 按法术属性给弹体上色，让玩家一眼分清火和风。
func set_element(element: int) -> void:
	sprite.modulate = Elements.tint(element)


func launch(new_direction: Vector3, new_damage: float, new_lifetime: float,
		new_speed: float) -> void:
	direction = new_direction.normalized()
	damage = new_damage
	lifetime = new_lifetime
	_remaining = new_lifetime
	speed = new_speed


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	_remaining -= delta
	if _remaining <= 0.0:
		queue_free()


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("take_damage"):
		body.take_damage(damage, direction, knockback)
		EventBus.damage_dealt.emit(body, damage, global_position)
	queue_free()
