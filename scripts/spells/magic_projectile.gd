extends Area3D
## 法术弹体：直线飞行，撞到敌人或超时后消失。
##
## 碰撞只查 Enemy 层（layer 3），所以不会误伤玩家。
## 每帧先用碰撞球从当前位置扫到下一帧位置（shape cast），
## 高弹速单帧跨过整只怪也不会漏；Area3D 的 body_entered 只做贴身兜底。

@export var speed: float = 18.0
@export var damage: float = 10.0
@export var lifetime: float = 2.0
@export var knockback: float = 2.5
const HitBurst := preload("res://scripts/fx/hit_burst.gd")

## 每种属性一张弹体贴图。新素材只画了火/冰/风/秘法；
## 水复用冰的蓝色弹，暗复用秘法的紫色弹。
const TEX_FIRE := preload("res://assets/sprites/proj_fire.png")
const TEX_ICE := preload("res://assets/sprites/proj_ice.png")
const TEX_WIND := preload("res://assets/sprites/proj_wind.png")
const TEX_ARCANE := preload("res://assets/sprites/proj_arcane.png")

var direction: Vector3 = Vector3.FORWARD
var element: int = 0

var _remaining: float = 2.0
var _spent: bool = false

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
	if _spent:
		return
	var motion := direction * speed * delta
	_sweep(motion)
	if _spent:
		return
	global_position += motion
	_remaining -= delta
	if _remaining <= 0.0:
		queue_free()


## 用弹体的碰撞球从当前位置扫到下一帧位置。cast_motion 只回答“会不会撞”，
## 再在碰撞点做 intersect_shape 找出具体敌人；高弹速也不会跳过。
func _sweep(motion: Vector3) -> void:
	var shape_node := get_node_or_null("Shape") as CollisionShape3D
	if shape_node == null or shape_node.shape == null or motion.length_squared() < 0.000001:
		return
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape_node.shape
	query.transform = global_transform
	query.motion = motion
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var fractions := space.cast_motion(query)
	if fractions.size() < 2 or fractions[1] >= 1.0:
		return
	var hit_pos := global_position + motion * fractions[1]
	var at := PhysicsShapeQueryParameters3D.new()
	at.shape = shape_node.shape
	at.transform = Transform3D(global_transform.basis, hit_pos + direction * 0.02)
	at.collision_mask = collision_mask
	at.exclude = [get_rid()]
	at.collide_with_bodies = true
	at.collide_with_areas = false
	for hit in space.intersect_shape(at, 8):
		var body := hit.get("collider") as Node3D
		if body != null and body.has_method("take_damage"):
			_hit_body(body)
			return


func _on_body_entered(body: Node3D) -> void:
	_hit_body(body)


func _hit_body(body: Node3D) -> void:
	if _spent:
		return
	_spent = true
	if body.has_method("take_damage"):
		# 属性相克在这里结算：打在被克制的属性上双倍，打到同属性减半。
		var defender: Variant = body.get("element")
		var defender_kind: int = defender if defender != null else -1
		var multiplier := Elements.effectiveness(element, defender_kind)
		var final_damage := damage * multiplier
		var hit_color: Variant = Elements.effectiveness_color(element, defender_kind)
		if body.has_method("take_hit"):
			# EnemyBase 统一在胸口锚点生成受击粒子 + 属性 HitFx，仅真正掉血才触发。
			body.call("take_hit", final_damage, direction, knockback, hit_color,
					HitBurst.STYLE_RANGED, element)
		else:
			# 非 EnemyBase 兼容对象（测试 Dummy 等）保持旧接口与六元素原 HitFx。
			body.take_damage(final_damage, direction, knockback, hit_color)
			HitFx.spawn(get_parent(), global_position, element,
					1.0 + float(body.get("radius") if body.get("radius") != null else 0.0))
		EventBus.damage_dealt.emit(body, final_damage, global_position)
	queue_free()
