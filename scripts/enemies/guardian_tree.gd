extends "res://scripts/enemies/guardian_idol.gd"
## 护法 · 树木：偷你的法术；偷到第 3 次会把自己的树弄枯，进入"枯死"窗口。
## 设计见 docs/art/guardians/01-树木护法.md。

@export var steal_interval: float = 5.0

var steals: int = 0
var withered_left: float = 0.0
var _steal_cd: float = 3.0


func _ready() -> void:
	super()
	add_to_group("guardian_tree")


func _update_movement(delta: float) -> void:
	if withered_left > 0.0:
		withered_left -= delta
		if withered_left <= 0.0:
			sprite.modulate = Color.WHITE
	_steal_cd -= delta
	if _steal_cd <= 0.0 and not is_dead():
		_steal_cd = steal_interval
		_steal_spell()
	super(delta)


## 偷一张法术：禁用 3 秒；每偷一次长一枚刻印，第 3 次触发枯死。
func _steal_spell() -> void:
	# 没有可偷的法术时也计一次（"抢走秘法"这个行为本身在累积）
	SpellBook.silence_random(3.0)
	steals += 1
	GuardianFx.shockwave(get_parent(), global_position, 2.2, Color(0.85, 0.72, 0.35))
	GuardianFx.themed("steal_beam", get_parent(), global_position, fx_theme, 0.02, false,
			Color(1.0, 0.9, 0.55))
	if steals >= 3 and withered_left <= 0.0:
		_wither()


## 枯死 8 秒：受到的伤害 ×2.5，身体变灰。
func _wither() -> void:
	withered_left = 8.0
	sprite.modulate = Color(0.72, 0.70, 0.62)
	GuardianFx.themed("wither_leaves", get_parent(), global_position, fx_theme, 0.02, true)
	EventBus.camera_shake_requested.emit(0.3, 0.3)


func is_withered() -> bool:
	return withered_left > 0.0


func take_damage(amount: float, from_direction: Vector3 = Vector3.ZERO,
		knockback: float = 2.5, hit_color: Variant = null) -> void:
	if is_withered():
		amount *= 2.5
	super(amount, from_direction, knockback, hit_color)
