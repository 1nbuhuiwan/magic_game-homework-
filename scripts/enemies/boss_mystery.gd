extends EnemyBase
## 第一关之后的「？？？」。
##
## 它不打架：现身、抬手、把主角打晕，然后一切黑掉。
## 所以：
##   * **不进 "enemy" 组** —— 玩家的自动施法不会去打它，击杀数也不加，
##     存档打包场上怪物时也会跳过它。
##   * **打不动** —— take_damage 直接吞掉。
##   * **不走地面** —— 原地飘着，脚下有雾。

@export var hover_amplitude: float = 0.16
@export var hover_speed: float = 1.8

var _clock: float = 0.0
var _base_y: float = 0.0


func _ready() -> void:
	super()
	_base_y = position.y
	contact_damage = 0.0
	move_speed = 0.0
	max_health = 99999.0
	health = max_health


## 打不动的，连闪红都不闪 —— 它根本不在乎。
func take_damage(_amount: float, _from_direction: Vector3 = Vector3.ZERO,
		_knockback: float = 0.0, _hit_color: Variant = null) -> void:
	pass


func _physics_process(delta: float) -> void:
	_clock += delta
	# 原地上下浮动，不追人也不落地
	position.y = _base_y + sin(_clock * hover_speed) * hover_amplitude
	velocity = Vector3.ZERO
	var dir := direction_to_player()
	if absf(dir.x) > 0.01:
		sprite.flip_h = dir.x < 0.0
	_update_visual(delta)


## 抬手那一瞬间：整个人亮起来，一圈黑紫色的冲击波推出去。
func play_knockout() -> void:
	sprite.modulate = Color(2.3, 1.7, 2.8)
	EventBus.camera_shake_requested.emit(1.4, 0.9)
	SkillRing.spawn(global_position, 6.5, Color(0.62, 0.45, 0.95))
	SkillRing.spawn(global_position, 3.2, Color(0.86, 0.78, 1.0))
	play_special("special", 0.55)
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color(1, 1, 1, 1), 0.55)


func move_anim() -> String:
	return "hover"
