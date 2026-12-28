extends EnemyBase
class_name GuardianIdol
## 护法「活神像」：森林关卡沿途的三位守关者。
##
## 设计见 docs/护法美术标准.md：石头做的、会动的神像，三招——
##   1. 掌击（近身两段扇形）
##   2. 砸地（预警圈 → 冲击波环，半径 4.5m）
##   3. 符文射线（法阵蓄力 → 贴地光束）
## HP 低于 50% 进入阶段二：出手更快、射线两连发、裂纹更亮。
##
## 基类负责死亡/受击/动画，这里只写"怎么动、怎么打"：
## 重写 `_update_movement()`，把 `_update_contact_attack()` 关掉（接触不伤人，全靠招式）。

@export var display_name: String = "石卫"
## 专属特效目录（fx/guardian/<fx_theme>/），四位护法各一套
@export var fx_theme: String = ""
@export var slam_damage: float = 18.0
@export var slam_radius: float = 4.5
@export var beam_damage: float = 12.0
@export var beam_length: float = 13.0
@export var sweep_damage: float = 10.0
@export var attack_gap: float = 2.6
@export var phase_two_at: float = 0.5

const SLAM_WARN_TIME := 0.75
const BEAM_CHARGE_TIME := 0.65

var _state: String = ""
var _t: float = 0.0
var _attack_cd: float = 1.6
var _phase_two: bool = false
var _hit_done: int = 0
var _rune: Node3D = null
var _tint: Color = Color(1.0, 0.82, 0.45)
## 交付的三套立绘/特效按元素分目录：火 = 根目录，霜 = frost，风 = wind。
var _fx_variant: String = ""


func _ready() -> void:
	# ⚠️ 必须在 super() 之前定好：基类 _ready 里要按变体目录建帧。
	sprite_variant = _variant_for(element)
	# 只有"石卫"那套立绘有 frost/wind 子目录；四护法各自的立绘是独立文件夹
	if sprite_variant != "":
		var dir := "res://assets/sprites/monsters/%s/%s" % [monster_id, sprite_variant]
		if DirAccess.open(dir) == null:
			sprite_variant = ""
	tint_sprite = false          # 立绘自带配色，不要再乘元素色
	_fx_variant = sprite_variant
	super()
	# 旧的"石卫"占位立绘 death_02..05 是站立姿势（导出错行），只保留两帧；
	# 四位护法自己的立绘 death 是完整的 6 帧，不能裁。
	if monster_id == "guardian":
		_trim_death_frames()
	add_to_group("boss")
	_tint = Elements.tint(element)
	_play_anim("spawn")
	GuardianFx.dust(get_parent(), global_position, _fx_variant)


## 死亡帧裁到 2 帧（闪白 → 碎石）。
func _trim_death_frames() -> void:
	var f := sprite.sprite_frames
	if f == null or not f.has_animation("death"):
		return
	while f.get_frame_count("death") > 2:
		f.remove_frame("death", f.get_frame_count("death") - 1)


## 元素 → 立绘/特效子目录。
func _variant_for(kind: int) -> String:
	match kind:
		Elements.Kind.ICE:
			return "frost"
		Elements.Kind.WIND:
			return "wind"
		_:
			return ""


## 接触伤害关掉：护法只靠三招打人，贴身蹭到不掉血。
func _update_contact_attack(_delta: float) -> void:
	pass


func _update_movement(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if not _phase_two and health <= max_health * phase_two_at:
		_enter_phase_two()
	if _state != "":
		_tick_attack(delta)
		return

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	if dist > 3.4:
		# 慢慢压过来，不追太急（给玩家绕后的空间）
		velocity.x = to_player.normalized().x * move_speed
		velocity.z = to_player.normalized().z * move_speed
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_attack_cd -= delta
		if _attack_cd <= 0.0:
			_choose_attack(dist)


func _choose_attack(dist: float) -> void:
	var roll := randf()
	if dist < 3.0 and roll < 0.45:
		_start("sweep")
	elif roll < 0.78:
		_start("slam")
	else:
		_start("beam")


func _start(state: String) -> void:
	_state = state
	_t = 0.0
	_hit_done = 0
	match state:
		"sweep":
			_play_anim("attack")
			GuardianFx.slash(get_parent(), global_position, _facing_dir(), _tint, _fx_variant)
		"slam":
			_play_anim("special_slam")
			GuardianFx.slam_warn(get_parent(), global_position, slam_radius, _fx_variant)
		"beam":
			_play_anim("special")
			_rune = GuardianFx.rune_circle(self, BEAM_CHARGE_TIME + 0.5, _tint, _fx_variant)


func _facing_dir() -> Vector3:
	var d := player.global_position - global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else Vector3.FORWARD


func _tick_attack(delta: float) -> void:
	_t += delta
	velocity.x = 0.0
	velocity.z = 0.0
	match _state:
		"sweep":
			# 两段：0.18s 和 0.45s，各打一次扇形
			if _hit_done == 0 and _t >= 0.18:
				_hit_done = 1
				_sweep_hit(1.0)
			if _hit_done == 1 and _t >= 0.45:
				_hit_done = 2
				_sweep_hit(1.35)
				GuardianFx.slash(get_parent(), global_position, -_facing_dir(), _tint, _fx_variant)
			if _t >= 0.72:
				_end()
		"slam":
			if _hit_done == 0 and _t >= SLAM_WARN_TIME:
				_hit_done = 1
				_slam()
			if _t >= SLAM_WARN_TIME + 0.4:
				_end()
		"beam":
			if _hit_done == 0 and _t >= BEAM_CHARGE_TIME:
				_hit_done = 1
				_fire_beam()
			# 阶段二：第二发（错开 0.3s）
			if _phase_two and _hit_done == 1 and _t >= BEAM_CHARGE_TIME + 0.3:
				_hit_done = 2
				_fire_beam()
			if _t >= BEAM_CHARGE_TIME + (0.7 if _phase_two else 0.45):
				_end()


func _end() -> void:
	_state = ""
	_t = 0.0
	_hit_done = 0
	_attack_cd = attack_gap * (0.7 if _phase_two else 1.0)
	_play_anim("idle")


func _sweep_hit(mult: float) -> void:
	if _player_in_cone(2.9, 100.0):
		_damage_player(sweep_damage * mult, 5.0)


func _slam() -> void:
	EventBus.camera_shake_requested.emit(0.35, 0.25)
	GuardianFx.shockwave(get_parent(), global_position, slam_radius, _tint, _fx_variant)
	GuardianFx.dust(get_parent(), global_position, _fx_variant)
	var d := player.global_position - global_position
	d.y = 0.0
	if d.length() <= slam_radius:
		_damage_player(slam_damage, 8.0)


func _fire_beam() -> void:
	var from := global_position + Vector3(0.0, 0.4, 0.0)
	var dir := _facing_dir()
	var to := from + dir * beam_length
	GuardianFx.beam(get_parent(), from, to, _tint, _fx_variant)
	# 贴地一条宽 1.4m 的判定：玩家到线段的距离够近就算中
	var p := player.global_position
	p.y = 0.0
	var a := Vector3(from.x, 0.0, from.z)
	var b := Vector3(to.x, 0.0, to.z)
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(0.001, ab.length_squared()), 0.0, 1.0)
	var closest := a + ab * t
	if p.distance_to(closest) <= 0.9:
		_damage_player(beam_damage, 6.0)
		PlayerEffects.apply_element_hit(element, 3.0)
	EventBus.camera_shake_requested.emit(0.18, 0.12)


func _player_in_cone(radius: float, half_angle_deg: float) -> bool:
	var off := player.global_position - global_position
	off.y = 0.0
	if off.length() > radius:
		return false
	var facing := _facing_dir()
	return facing.dot(off.normalized()) >= cos(deg_to_rad(half_angle_deg))


func _damage_player(amount: float, impulse: float) -> void:
	GameState.damage_player(amount * PlayerEffects.damage_taken_scale(element))
	PlayerEffects.apply_element_hit(element, impulse)


func _enter_phase_two() -> void:
	_phase_two = true
	_tint = Color(1.0, 0.95, 0.82)
	sprite.modulate = Color(1.25, 1.12, 0.95)
	EventBus.camera_shake_requested.emit(0.3, 0.35)
	GuardianFx.shockwave(get_parent(), global_position, slam_radius, _tint, _fx_variant)


func _die() -> void:
	GuardianFx.rubble(get_parent(), global_position, _fx_variant)
	GuardianFx.shockwave(get_parent(), global_position, slam_radius, _tint, _fx_variant)
	super._die()
