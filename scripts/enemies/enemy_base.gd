class_name EnemyBase
extends CharacterBody3D
## 敌人公共部分：血量、受击、死亡、属性、贴身攻击。
##
## 移动方式由子类重写 `_update_movement()`：
##   slime.gd   一跳一跳
##   beast.gd   走近后蓄力冲撞
##   goblin.gd  保持距离扔石头
##
## 属性相克在这里落地：挨打时按"攻击方属性 vs 自己属性"算倍率。

const Orb := preload("res://scripts/world/xp_orb.gd")
const Sound := preload("res://scripts/fx/combat_sound.gd")
const HitBurst := preload("res://scripts/fx/hit_burst.gd")
const HIT_PAUSE := 0.033
const RECOIL_TIME := 0.115
const RECOIL_COOLDOWN := 0.26
## EnemyBase 接管的属性 HitFx 缩到原尺寸的约 0.55，避免盖过受击粒子。
const HIT_FX_SCALE := 0.55

var _impact_left := 0.0
var _impact_cd := 0.0
var _recoil := Vector3.ZERO

@export_group("属性")
@export var element: Elements.Kind = Elements.Kind.NONE
## 每次命中推动玩家数值的基准量（推哪条、往哪边，由 element 决定）。
@export var impulse: float = 4.0

@export_group("移动")
@export var move_speed: float = 3.2
@export var gravity: float = 24.0

@export_group("战斗")
@export var max_health: float = 30.0
@export var contact_damage: float = 8.0
@export var attack_interval: float = 1.0
@export var attack_range: float = 1.15
@export var knockback_resistance: float = 0.5
## 攻击前的蓄势时间。玩家在这段时间里闪避 = 处决。
@export var attack_windup: float = 0.45

@export_group("掉落")
@export var xp_reward: float = 4.0

@export_group("关卡强度")
## 关卡给的强度倍率。1.0 = 面板上写的原始数值。
##
## **必须在 add_child 之前设好** —— `_ready` 里会拿它算血量上限，
## 之后再改就只会得到一只"一出生就残血"的怪。
@export var power_scale: float = 1.0
## 强度涨了，经验也得跟着涨一点，不然玩家升级跟不上难度。
const XP_SCALE_RATIO := 0.6

@export_group("动画")
## 对应 assets/sprites/monsters/ 下的目录名；留空则用静态 enemy.png 兜底。
@export var monster_id: String = ""
@export var frame_fps: float = 12.0
## 立绘子目录：留空用 monsters/<monster_id>/，填 "frost" 就用 monsters/<monster_id>/frost/。
@export var sprite_variant: String = ""
## 立绘自带元素配色时关掉染色（护法交付的三套立绘已经是彩色的）。
@export var tint_sprite: bool = true

@onready var sprite: AnimatedSprite3D = $Sprite

var health: float = 0.0
var player: Node3D = null

var _attack_cooldown: float = 0.0
var _winding_up: float = 0.0
var _retreating: bool = false
var _flash_tween: Tween = null
## 仅在 take_hit 同步调用 take_damage 期间有效，调用返回前立即还原，不跨帧污染下一击。
var _hit_source_active: bool = false

## 泥沼之类的减速：1.0 = 正常速度。取最慢的一次，到时间自己恢复。
var slow_scale: float = 1.0
var _slow_left: float = 0.0

var _dead: bool = false
var _hurt_time: float = 0.0
var _spawn_lock: float = 0.0
var _special_left: float = 0.0
## 单次动作播完后，在同一个蓄势/特技状态里不要重播。
var _one_shot_done: String = ""

const MONSTER_ACTIONS := {
	"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4,
	"special_slam": 6, "special_roar": 6, "hover": 6, "special": 6,
}
const LOOP_ACTIONS := ["idle", "move", "hover"]


func _ready() -> void:
	# 先按关卡强度放大，再定血量 —— 顺序反了怪会残血。
	if not is_equal_approx(power_scale, 1.0):
		max_health *= power_scale
		contact_damage *= power_scale
		xp_reward *= 1.0 + (power_scale - 1.0) * XP_SCALE_RATIO
	health = max_health
	sprite.modulate = _sprite_tint()
	_build_frames()
	sprite.animation_finished.connect(_on_anim_finished)
	_play_anim("spawn")
	_spawn_lock = 4.0 / frame_fps if _has_anim("spawn") else 0.0
	player = get_tree().get_first_node_in_group("player") as Node3D


func _physics_process(delta: float) -> void:
	# 死了就彻底停：不追人、不走位、不挨打（蓄力条也不许再走）。
	# 只留 _process 播死亡动画，等 _die() 里的计时器回收节点。
	if _dead:
		return
	_tick_slow(delta)
	# 撤退中：背对玩家跑开，边跑边淡出
	if _retreating:
		var away := -direction_to_player()
		velocity.x = away.x * 7.0
		if PlayerEffects.swimming:
			velocity.y = away.z * 7.0
			velocity.z = 0.0
		else:
			velocity.z = away.z * 7.0
		_apply_gravity(delta)
		move_and_slide()
		return
	_apply_gravity(delta)
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D
	_impact_cd = maxf(0.0, _impact_cd - delta)
	if _impact_left > 0.0:
		# 停顿只影响被击中的普通怪，保持重力和墙体碰撞。
		var speed := 0.0 if _impact_left > RECOIL_TIME else _impact_left / RECOIL_TIME
		velocity.x = _recoil.x * speed
		if PlayerEffects.swimming:
			velocity.y = _recoil.y * speed
			velocity.z = 0.0
		else:
			velocity.z = _recoil.z * speed
		_impact_left = maxf(0.0, _impact_left - delta)
		move_and_slide()
		return
	_update_movement(delta)
	if PlayerEffects.swimming:
		# 游泳模式：子类按老习惯把“前后”写进 velocity.z（见 direction_to_player），
		# 这里映射到真正的竖直方向 y —— 上就是上、下就是下，z 恒为 0。
		velocity.y = velocity.z
		velocity.z = 0.0
	_apply_slow()
	move_and_slide()
	_update_facing()
	_update_contact_attack(delta)


## 子类重写这个。基类默认是直线走过去。
func _update_movement(_delta: float) -> void:
	if not is_instance_valid(player):
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var to_player := player.global_position - global_position
	if PlayerEffects.swimming:
		to_player = Vector3(to_player.x, 0.0, to_player.y)
	else:
		to_player.y = 0.0
	var distance := to_player.length()
	if distance > attack_range and distance > 0.001:
		var direction := to_player.normalized()
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	else:
		velocity.x = 0.0
		velocity.z = 0.0


## 正在蓄势（马上要打）—— 玩家此时闪避可以处决。
func is_winding_up() -> bool:
	return _winding_up > 0.0


## 处决时取消蓄力。**子类必须覆盖 `_on_cancel_windup()` 清自己的状态机**
## （哥布林的投掷计时、魔兽的蓄力/冲撞）—— 只清基类的 `_winding_up` 不够，
## 否则处决完下一帧照样出手（2026-12-02 审查 S4）。
func cancel_windup() -> void:
	_winding_up = 0.0
	sprite.modulate = _sprite_tint()
	_on_cancel_windup()


## 子类覆盖点：默认没有额外状态。
func _on_cancel_windup() -> void:
	pass


## 死了没有（尸体已退出敌人组，不该再被瞄准/结算击杀）。
func is_dead() -> bool:
	return _dead


## 快速结束蓄势（被处决时调用）。

## 被泥沼等拖住：减速到 scale，持续 duration。取最慢的一次，时间不叠加。
func apply_slow(scale: float, duration: float) -> void:
	slow_scale = minf(slow_scale, clampf(scale, 0.1, 1.0))
	_slow_left = maxf(_slow_left, duration)


func is_slowed() -> bool:
	return _slow_left > 0.0


func _tick_slow(delta: float) -> void:
	if _slow_left <= 0.0:
		return
	_slow_left = maxf(0.0, _slow_left - delta)
	if _slow_left <= 0.0:
		slow_scale = 1.0


## 只压平水平速度，子类各自写的移动逻辑不用改。
func _apply_slow() -> void:
	if slow_scale < 1.0:
		velocity.x *= slow_scale
		if PlayerEffects.swimming:
			velocity.y *= slow_scale
		else:
			velocity.z *= slow_scale


## 朝玩家的方向，没有玩家就返回零。
func direction_to_player() -> Vector3:
	if not is_instance_valid(player):
		return Vector3.ZERO
	var to_player := player.global_position - global_position
	if PlayerEffects.swimming:
		# 侧视海洋：水平 = x，竖直 = y。竖直分量编码进返回向量的 z，
		# 各敌人的 velocity.x / velocity.z 两行老代码不用改，基类会映射回 y。
		var enc := Vector3(to_player.x, 0.0, to_player.y)
		return enc.normalized() if enc.length() > 0.001 else Vector3.ZERO
	to_player.y = 0.0
	return to_player.normalized() if to_player.length() > 0.001 else Vector3.ZERO


func distance_to_player() -> float:
	if not is_instance_valid(player):
		return INF
	return global_position.distance_to(player.global_position)


## 打中玩家。子类可以重写来改伤害或加特效。
func strike() -> void:
	GameState.damage_player(contact_damage * PlayerEffects.damage_taken_scale(element))
	PlayerEffects.apply_element_hit(element, impulse)
	EventBus.camera_shake_requested.emit(0.12, 0.15)


## 命中反馈包装入口：尾部带 style / element，内部同步走现有动态分派 take_damage。
## 比较伤前伤后 health，只有真的掉血才生成特效；临时来源状态返回前立即还原。
func take_hit(amount: float, from_direction: Vector3 = Vector3.ZERO,
		knockback: float = 2.5, hit_color: Variant = null,
		style_kind: int = HitBurst.STYLE_GENERIC, element_kind: int = -1) -> void:
	var before := health
	var prev_active := _hit_source_active
	_hit_source_active = true
	call("take_damage", amount, from_direction, knockback, hit_color)
	var dropped := health < before
	_hit_source_active = prev_active
	if dropped and not prev_active:
		_spawn_hit_feedback(from_direction, style_kind, element_kind, hit_color)


## 六种属性（火/风/冰/水/暗/秘法）保留各自的 HitFx；NONE 不再冒充秘法白团。
func _has_element_hit_fx(element_kind: int) -> bool:
	return element_kind >= Elements.Kind.FIRE and element_kind <= Elements.Kind.ARCANE


## 胸口高度按碰撞体高度适配；机器人（monster_id 带 robot）用金属反馈。
## HitFx 与 hit_particles 共用同一个胸口锚点（见 HitBurst.anchor_for）。
func _spawn_hit_feedback(from_direction: Vector3, style_kind: int,
		element_kind: int, hit_color: Variant) -> void:
	var fx_parent := get_tree().current_scene
	if fx_parent == null:
		fx_parent = get_parent()
	if fx_parent == null or not fx_parent.is_inside_tree():
		return
	var chest_y := 1.1
	var size_scale := 1.0
	var col := get_node_or_null("Collision") as CollisionShape3D
	if col != null and col.shape is CapsuleShape3D:
		var cap := col.shape as CapsuleShape3D
		chest_y = col.position.y + cap.height * 0.15
		size_scale = clampf(cap.height / 2.2, 0.45, 1.45)
	elif col != null and col.shape is BoxShape3D:
		var box := col.shape as BoxShape3D
		chest_y = col.position.y + box.size.y * 0.15
		size_scale = clampf(box.size.y / 2.2, 0.45, 1.45)
	var color := HitBurst.color_for(element_kind, hit_color)
	if style_kind == HitBurst.STYLE_MELEE:
		color = Color(1.0, 0.84, 0.34)
	var metal := monster_id.contains("robot")
	var base_pos := global_position + Vector3(0.0, chest_y, 0.0)
	var hit_pos := HitBurst.anchor_for(self, base_pos, from_direction)
	HitBurst.spawn(fx_parent, hit_pos, from_direction, color, style_kind, metal,
			size_scale, element_kind, true)
	if style_kind != HitBurst.STYLE_MELEE and _has_element_hit_fx(element_kind):
		var fx := HitFx.spawn(fx_parent, hit_pos, element_kind, 1.0)
		var sprite := fx as AnimatedSprite3D
		if sprite != null:
			sprite.pixel_size *= HIT_FX_SCALE


## amount 已经算进过属性相克了，这里只管扣血和表现。
func take_damage(amount: float, from_direction: Vector3 = Vector3.ZERO,
		knockback: float = 2.5, hit_color: Variant = null) -> void:
	if health <= 0.0 or amount <= 0.0:
		return
	health -= amount
	Sound.play(get_tree().current_scene, Sound.HIT)
	var color: Color = hit_color if hit_color != null else Color(1.0, 0.95, 0.85)
	DamageNumber.spawn(get_tree().current_scene,
			global_position + Vector3.UP * 1.5, amount, color)
	_flash()
	if _hurt_time <= 0.0 and not _dead:
		_hurt_time = 0.16
		_play_anim("hurt")

	var push: Vector3
	if PlayerEffects.swimming:
		push = Vector3(from_direction.x, from_direction.y, 0.0)
	else:
		push = Vector3(from_direction.x, 0.0, from_direction.z)
	var impulse_speed := knockback * (1.0 - clampf(knockback_resistance, 0.0, 1.0))
	if impulse_speed > 0.0 and not push.is_zero_approx() and _impact_cd <= 0.0 and not is_in_group("boss"):
		_recoil = push.normalized() * minf(13.0, impulse_speed * 5.0)
		_impact_left = HIT_PAUSE + RECOIL_TIME
		_impact_cd = RECOIL_COOLDOWN

	if not _hit_source_active:
		_spawn_hit_feedback(from_direction, HitBurst.STYLE_GENERIC, -1, hit_color)
	if health <= 0.0:
		_die()


func _process(delta: float) -> void:
	_update_visual(delta)


func _apply_gravity(delta: float) -> void:
	if PlayerEffects.swimming:
		return          # 侧视海洋：水里没有地面，敌人也不会往下掉
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta


func _update_facing() -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length_squared() > 0.04:
		sprite.flip_h = CameraUtil.faces_left(flat)


func _update_contact_attack(delta: float) -> void:
	if _dead or not is_instance_valid(player) or distance_to_player() > attack_range:
		_winding_up = 0.0
		return
	# 蓄势中：给玩家 0.45 秒的预警窗口，这段时间闪避就是处决
	if _winding_up > 0.0:
		_winding_up -= delta
		sprite.modulate = Color(2.4, 1.7, 1.2)
		if _winding_up <= 0.0:
			sprite.modulate = _sprite_tint()
			strike()
		return
	_attack_cooldown -= delta
	if _attack_cooldown > 0.0:
		return
	_attack_cooldown = attack_interval
	_winding_up = attack_windup


## 立绘染色：默认按元素染；护法这种自带配色的立绘返回白色（不染）。
func _sprite_tint() -> Color:
	return Elements.tint(element) if tint_sprite else Color.WHITE


func _flash() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	sprite.modulate = Color(2.2, 0.7, 0.7)
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite, "modulate", _sprite_tint(), 0.14)


## BOSS 登场时调用：小怪退场。
func retreat() -> void:
	if _retreating:
		return
	_retreating = true
	_winding_up = 0.0
	var tw := create_tween()
	tw.tween_property(sprite, "modulate:a", 0.0, 2.6)
	tw.tween_callback(queue_free)


func _die() -> void:
	if _dead:
		return
	_dead = true
	# 尸体立刻退出「敌人」集合：不再被自动瞄准/范围伤害/
	# 近战扫击选中，也不撞玩家（否则尸体会继续挡路）。
	remove_from_group("enemy")
	var boss := is_in_group("boss")
	remove_from_group("boss")
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	cancel_windup()
	# 首领死亡信号可能立即触发存档或切场景，须先结算。
	if boss:
		GameState.add_xp(xp_reward)
	elif xp_reward > 0.0:
		var orb := Orb.new()
		orb.reward = xp_reward
		orb.target = player
		get_tree().current_scene.add_child(orb)
		orb.global_position = global_position
	EventBus.enemy_died.emit(self, global_position)
	_play_anim("death")
	var cleanup := create_tween()
	cleanup.tween_interval(6.0 / frame_fps + 0.1)
	cleanup.tween_callback(queue_free)


func _build_frames() -> void:
	var frames := SpriteFrames.new()
	var dir := "res://assets/sprites/monsters/%s" % monster_id
	if sprite_variant != "":
		dir += "/" + sprite_variant
	var has_dir := monster_id != "" and DirAccess.open(dir) != null
	for action in MONSTER_ACTIONS:
		var count: int = MONSTER_ACTIONS[action]
		var added := 0
		if has_dir:
			for i in range(count):
				var path := "%s/%s_%02d.png" % [dir, action, i]
				if ResourceLoader.exists(path):
					var tex := load(path) as Texture2D
					if tex != null:
						if not frames.has_animation(action):
							frames.add_animation(action)
						frames.add_frame(action, tex)
						added += 1
		if added > 0:
			frames.set_animation_speed(action, frame_fps)
			frames.set_animation_loop(action, action in LOOP_ACTIONS)
	if not frames.has_animation("idle"):
		var fallback := load("res://assets/sprites/enemy.png") as Texture2D
		if fallback != null:
			frames.add_animation("idle")
			frames.add_frame("idle", fallback)
			frames.set_animation_speed("idle", 1.0)
			frames.set_animation_loop("idle", true)
	sprite.sprite_frames = frames


func _has_anim(name: String) -> bool:
	return sprite.sprite_frames != null and sprite.sprite_frames.has_animation(name) 			and sprite.sprite_frames.get_frame_count(name) > 0


func _play_anim(name: String) -> void:
	if not _has_anim(name):
		if name != "idle":
			_play_anim("idle")
		return
	if sprite.animation == name and sprite.is_playing():
		return
	sprite.play(name)


func _move_or_idle() -> String:
	var flat: Vector3
	if PlayerEffects.swimming:
		flat = Vector3(velocity.x, velocity.y, 0.0)
	else:
		flat = Vector3(velocity.x, 0.0, velocity.z)
	return move_anim() if flat.length() > 0.2 else "idle"


func _update_visual(delta: float) -> void:
	if _dead:
		return
	if _spawn_lock > 0.0:
		_spawn_lock -= delta
		if _spawn_lock <= 0.0:
			_play_anim("idle")
		return
	if _special_left > 0.0:
		_special_left -= delta
		if _special_left <= 0.0:
			_play_anim(_move_or_idle())
		return
	if _hurt_time > 0.0:
		_hurt_time -= delta
		if _hurt_time <= 0.0:
			_play_anim(_move_or_idle())
		return
	var special := special_anim()
	if special != "":
		if _one_shot_done == special:
			return
		if _has_anim(special):
			_play_anim(special)
		else:
			_play_anim("attack")
		return
	if is_winding_up():
		if _one_shot_done != "attack":
			_play_anim("attack")
		return
	_one_shot_done = ""
	_play_anim(_move_or_idle())


func _on_anim_finished() -> void:
	if _dead:
		return
	# 单次动作播完就停在末帧；等蓄势/特技状态结束再切回 idle/move。
	if sprite.animation == "attack" or sprite.animation.begins_with("special"):
		_one_shot_done = sprite.animation
		return
	if _spawn_lock > 0.0 or _special_left > 0.0 or _hurt_time > 0.0:
		return
	_update_visual(0.0)


func special_anim() -> String:
	return ""


func move_anim() -> String:
	return "move"


func play_special(anim: String, duration: float = 0.55) -> void:
	_special_left = duration
	_play_anim(anim)
