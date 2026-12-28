extends Sprite3D
## 落地后浮动，进入吸附范围后持续跟随。远处遗留的奖励稍后自动飞回。

const MAGNET_RADIUS := 4.5
const PICKUP_RADIUS := 0.58
const RETURN_DELAY := 12.0
const Sound := preload("res://scripts/fx/combat_sound.gd")
const ORB := preload("res://assets/sprites/projectile.png")

var reward: float
var target: Node3D
var _age := 0.0
var _speed := 0.0
var _home_y: float = NAN


func _ready() -> void:
	add_to_group("xp_orb")
	texture = ORB
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pixel_size = 0.01725
	modulate = Color(0.48, 1.0, 0.65)
	offset = Vector2(0, ORB.get_height() * 0.5)


func _physics_process(delta: float) -> void:
	if GameState.dead:
		return
	_age += delta
	if is_nan(_home_y):
		_home_y = global_position.y
	var p := global_position
	if PlayerEffects.swimming:
		# 侧视海洋：经验球浮在掉出来的高度，不往水面 (y=0.12) 跳
		p.y = _home_y + 0.08 * sin(_age * 5.0) + 0.30 * sin(PI * minf(_age / 0.30, 1.0))
	else:
		p.y = 0.12 + 0.055 * sin(_age * 5.0) + 0.42 * sin(PI * minf(_age / 0.30, 1.0))
	global_position = p
	if _age < 0.10:
		return
	if not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node3D
		if target == null:
			return
	var goal := target.global_position
	if not PlayerEffects.swimming:
		goal.y = p.y
	var distance := p.distance_to(goal)
	if _speed == 0.0 and distance > MAGNET_RADIUS and _age < RETURN_DELAY:
		return
	_speed = minf(24.0, maxf(4.0, _speed) + 62.0 * delta)
	if distance <= PICKUP_RADIUS + _speed * delta:
		set_physics_process(false)
		GameState.add_xp(reward)
		Sound.play(get_parent(), Sound.PICKUP)
		queue_free()
	else:
		global_position = p.move_toward(goal, _speed * delta)
