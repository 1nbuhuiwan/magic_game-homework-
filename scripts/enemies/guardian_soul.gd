extends "res://scripts/enemies/guardian_idol.gd"
## 护法 · 灵魂：默认隐身、不可打；被净化咒照到才现形 6 秒。
## 设计见 docs/art/guardians/03-灵魂护法.md。

var revealed_left: float = 0.0


func _ready() -> void:
	super()
	add_to_group("soul_guardian")
	visible = false


func _update_movement(delta: float) -> void:
	if revealed_left > 0.0:
		revealed_left -= delta
		if revealed_left <= 0.0:
			_hide_again()
	super(delta)


## 净化咒照到：现形 6 秒、清掉身上的负面（这里只做现形）。
func reveal_for(seconds: float) -> void:
	revealed_left = maxf(revealed_left, seconds)
	visible = true
	GuardianFx.shockwave(get_parent(), global_position, 3.0, Color(0.78, 0.62, 1.0))
	GuardianFx.themed("purify_burst", get_parent(), global_position, fx_theme, 0.02, true,
			Color(0.9, 0.8, 1.0))


func is_revealed() -> bool:
	return revealed_left > 0.0


func _hide_again() -> void:
	visible = false


func take_damage(amount: float, from_direction: Vector3 = Vector3.ZERO,
		knockback: float = 2.5, hit_color: Variant = null) -> void:
	if not is_revealed():
		return
	super(amount * 1.5, from_direction, knockback, hit_color)
