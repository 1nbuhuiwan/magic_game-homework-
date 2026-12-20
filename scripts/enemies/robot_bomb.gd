extends RobotElite
## 自爆机：贴上来点引信，约 1.1 秒后炸一圈。
##
## 杀法：**在引信烧完前把它打掉就不炸**（近战 / 远程都行，别被它贴到）。
## 炸的时候有 1.1 秒的倒计时（身体变红、越闪越快），跑出 4.5 米就安全。

@export var fuse_time: float = 1.1
@export var trigger_range: float = 3.0
@export var blast_radius: float = 4.5
@export var blast_damage: float = 28.0
@export var blast_impulse: float = 8.0

var _fuse: float = -1.0
var _exploded: bool = false


func special_anim() -> String:
	return "special" if _fuse >= 0.0 else ""


func is_winding_up() -> bool:
	return false


func _update_movement(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		velocity = Vector3.ZERO
		return
	if _fuse >= 0.0:
		velocity = Vector3.ZERO
		_fuse -= delta
		# 越临近爆炸闪得越快
		var rate := 22.0 - _fuse * 12.0
		sprite.modulate = Color(1.0 + absf(sin(_fuse * rate)) * 1.4, 0.55, 0.5) \
				if _fuse > 0.35 else Color(2.4, 0.7, 0.6)
		if _fuse <= 0.0:
			_explode()
		return
	var d := direction_to_player()
	velocity.x = d.x * move_speed
	velocity.z = d.z * move_speed
	if distance_to_player() <= trigger_range:
		_fuse = fuse_time
		velocity = Vector3.ZERO
		_play_anim("special")
		EventBus.camera_shake_requested.emit(0.12, 0.1)


func _explode() -> void:
	_exploded = true
	EventBus.camera_shake_requested.emit(0.5, 0.3)
	SkillRing.spawn(global_position, blast_radius, Color(1.0, 0.5, 0.3))
	if _player_within(blast_radius):
		_hit_player(blast_damage, blast_impulse)
	_die()


func _die() -> void:
	if not _exploded and _fuse >= 0.0:
		# 引信烧到一半被打掉：不炸（这就是它的杀法）
		_fuse = -1.0
	else:
		_fuse = -1.0
	super._die()
