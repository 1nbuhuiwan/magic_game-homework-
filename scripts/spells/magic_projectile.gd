extends Area3D
## 法术弹体：直线飞行，撞到敌人或超时后消失。
##
## 碰撞只查 Enemy 层（layer 3），所以不会误伤玩家。
## 速度很快时可能穿过敌人，正式版把 Area3D 换成射线检测更保险。

@export var speed: float = 18.0
@export var damage: float = 10.0
@export var lifetime: float = 2.0
@export var knockback: float = 2.5

## 每种属性一张弹体贴图。新素材只画了火/冰/风/秘法；
## 水复用冰的蓝色弹，暗复用秘法的紫色弹。
const TEX_FIRE := preload("res://assets/sprites/proj_fire.png")
const TEX_ICE := preload("res://assets/sprites/proj_ice.png")
const TEX_WIND := preload("res://assets/sprites/proj_wind.png")
const TEX_ARCANE := preload("res://assets/sprites/proj_arcane.png")

var direction: Vector3 = Vector3.FORWARD
var element: int = 0

var _remaining: float = 2.0

@onready var sprite: Sprite3D = $Sprite


func _ready() -> void:
	body_entered.connect(_on_body_entered)


## 按法术属性换弹体贴图，让玩家一眼分清火和风。
func set_element(new_element: int) -> void:
	element = new_element
	var tex: Texture2D = null
	match new_element:
		Elements.Kind.FIRE:
			tex = TEX_FIRE
		Elements.Kind.ICE, Elements.Kind.WATER:
			tex = TEX_ICE
		Elements.Kind.WIND:
			tex = TEX_WIND
		Elements.Kind.DARK, Elements.Kind.ARCANE:
			tex = TEX_ARCANE
	if tex != null:
		sprite.texture = tex
		sprite.modulate = Color.WHITE
	else:
		sprite.modulate = Elements.tint(new_element)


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
		# 属性相克在这里结算：打在被克制的属性上双倍，打到同属性减半。
		var defender: Variant = body.get("element")
		var defender_kind: int = defender if defender != null else -1
		var multiplier := Elements.effectiveness(element, defender_kind)
		body.take_damage(damage * multiplier, direction, knockback,
				Elements.effectiveness_color(element, defender_kind))
		EventBus.damage_dealt.emit(body, damage * multiplier, global_position)
	queue_free()
