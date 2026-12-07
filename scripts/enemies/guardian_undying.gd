extends "res://scripts/enemies/guardian_idol.gd"
## 护法 · 不死：正面打不死，血空了会再生；只有把它和玩家一起关进"飞升者住所"的
## 结界圈里 1.5 秒（闭门）才会真正死亡。
## 设计见 docs/art/guardians/04-不死护法.md。

@export var seal_radius: float = 3.0

var seal_center: Vector3 = Vector3.ZERO
var masks_grown: int = 0
var _regrow_lock: float = 0.0

signal sealed


func _ready() -> void:
	super()
	add_to_group("guardian_undying")


func _update_movement(delta: float) -> void:
	if _regrow_lock > 0.0:
		_regrow_lock -= delta
	super(delta)


func set_seal(center: Vector3, radius: float) -> void:
	seal_center = center
	seal_radius = radius


func in_seal(p: Vector3) -> bool:
	return p.distance_to(seal_center) <= seal_radius


## 玩家和他都在结界里 → 闭门，直接死亡。
func try_seal(player: Node3D) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	if in_seal(global_position) and in_seal(player.global_position):
		_seal()
		return true
	return false


func _seal() -> void:
	if is_dead():
		return
	GuardianFx.shockwave(get_parent(), seal_center, seal_radius + 1.0, Color(0.95, 0.88, 0.6))
	GuardianFx.themed("seal_ring", get_parent(), seal_center, fx_theme, 0.02, true,
			Color(1.0, 0.95, 0.7))
	GuardianFx.themed("door_close", get_parent(), seal_center, fx_theme, 0.02, false,
			Color(1.0, 0.95, 0.7))
	sealed.emit()
	force_death()


## 闭门后的真死：跳过再生。
func force_death() -> void:
	_dying_by_seal = true
	_regrow_lock = 0.0
	health = 1.0
	take_damage(9999.0)


var _dying_by_seal: bool = false


func take_damage(amount: float, from_direction: Vector3 = Vector3.ZERO,
		knockback: float = 2.5, hit_color: Variant = null) -> void:
	if is_dead() or _regrow_lock > 0.0:
		return
	if _dying_by_seal:
		super(amount, from_direction, knockback, hit_color)
		return
	if health - amount > 0.0:
		super(amount, from_direction, knockback, hit_color)
		return
	# 会被打死 → 再生：回满、无敌 1.2s、多长一张面具（这一下不再吃伤害）
	_regrow()


func _regrow() -> void:
	health = max_health
	_regrow_lock = 1.2
	masks_grown += 1
	sprite.modulate = Color(1.2, 1.05, 1.3)
	var tw := create_tween()
	tw.tween_property(sprite, "modulate", Color.WHITE, 0.4)
	GuardianFx.shockwave(get_parent(), global_position, 3.4, Color(0.55, 0.30, 0.85))
	GuardianFx.themed("regrow", get_parent(), global_position, fx_theme, 0.02, true,
			Color(0.8, 0.6, 1.0))
