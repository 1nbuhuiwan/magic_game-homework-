extends "res://scripts/enemies/guardian_idol.gd"
## 护法 · 高阶魔法：不枯竭时免疫伤害；每次大招后有 5 秒法力空档，只有这时能打。
## 设计见 docs/art/guardians/02-高阶魔法护法.md。

const MANA_GAP_TIME := 5.0

var mana_gap_left: float = 0.0
var _was_attacking: bool = false


func _ready() -> void:
	super()
	add_to_group("guardian_archmage")


func _update_movement(delta: float) -> void:
	if mana_gap_left > 0.0:
		mana_gap_left -= delta
		if mana_gap_left <= 0.0:
			sprite.modulate = Color.WHITE
		# 空档期：站着不动、不攻击（给玩家输出窗口）
		velocity.x = 0.0
		velocity.z = 0.0
		return
	super(delta)


func _end() -> void:
	# 大招收招 → 进入法力空档
	super()
	mana_gap_left = MANA_GAP_TIME
	sprite.modulate = Color(0.62, 0.62, 0.66)
	GuardianFx.themed("mana_gap_ring", get_parent(), global_position, fx_theme, 0.02, true,
			Color(1.0, 0.92, 0.6))


func in_mana_gap() -> bool:
	return mana_gap_left > 0.0


func take_damage(amount: float, from_direction: Vector3 = Vector3.ZERO,
		knockback: float = 2.5, hit_color: Variant = null) -> void:
	if not in_mana_gap():
		# 护盾：打上去只冒火花
		GuardianFx.shockwave(get_parent(), global_position, 1.6, Color(0.7, 0.62, 1.0))
		return
	super(amount * 2.5, from_direction, knockback, hit_color)
