extends CharacterBody3D
## 玩家角色。
##
## 操作只有走位 + 一个交互键，和割草类游戏保持一致：
## 打怪交给 SpellCaster 自动施法，玩家只负责"站哪儿、往哪走"。
## 移动方向按相机换算，所以按"上"永远是屏幕上往画面里走。

@export_group("移动")
@export var move_speed: float = 7.0
@export var acceleration: float = 70.0
@export var friction: float = 65.0
@export var gravity: float = 24.0

@export_group("闪避与处决")
## 闪避冲刺速度
@export var dodge_speed: float = 24.0
## 冲刺持续
@export var dodge_time: float = 0.16
## 闪避冷却
@export var dodge_cooldown: float = 0.9
## 闪避的无敌时间（比冲刺稍长，容错）
@export var dodge_invuln: float = 0.30
## 处决的索敌范围
@export var execute_range: float = 8.0
## 处决伤害（无副作用）
@export var execute_damage: float = 120.0

## 精神崩溃时，平均多久看到一次幻影（严重程度越高越频繁）。
@export var phantom_interval: float = 2.6

@onready var rig: FrameActor = $Rig
@onready var interact_area: Area3D = $InteractArea

var _input: Vector2 = Vector2.ZERO
var _interact_target: Node3D = null
var _phantom_timer: float = 0.0
var _dodge_timer: float = 0.0
var _dodge_cd: float = 0.0
var _invuln: float = 0.0
var _dodge_dir: Vector3 = Vector3.FORWARD
var _facing_left: bool = false


func _ready() -> void:
	interact_area.area_entered.connect(_on_interact_area_entered)
	interact_area.area_exited.connect(_on_interact_area_exited)
	Mage.loadout_changed.connect(_on_loadout_changed)
	Mage.active_changed.connect(_on_active_changed)
	# 主角专属数值变了（比如骷髅人长成凡人）就重染一次
	HeroStats.changed.connect(_sync_hero_tint)
	_on_loadout_changed(Mage.primary)
	_sync_hero_tint()
	EventBus.player_spawned.emit(self)


func _physics_process(delta: float) -> void:
	# 剧情里被打晕：完全交不出操作，原地停住，整个人发灰。
	if GameState.unconscious:
		velocity.x = 0.0
		velocity.z = 0.0
		if PlayerEffects.swimming:
			velocity.y = move_toward(velocity.y, 0.0, friction * delta)
		elif is_on_floor():
			velocity.y = 0.0
		else:
			velocity.y -= gravity * delta
		move_and_slide()
		rig.set_motion(0.0, _facing_left)
		rig.set_tint(Color(0.42, 0.40, 0.5))
		return
	_tick_dodge(delta)
	_read_input()
	_apply_movement(delta)
	move_and_slide()
	_update_rig_motion()
	_update_status_feedback()


func _process(delta: float) -> void:
	_update_phantoms(delta)


func _unhandled_input(event: InputEvent) -> void:
	# 调试（F10）：打印场上所有“漂浮在关卡根节点下的特效/装饰节点”，附带世界
	# 坐标和离主角的距离。再看到“远处出现一个很大的特效”时按一下，日志就能
	# 直接指出那是哪个节点、谁生成的。
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_F10:
			_dump_suspect_fx()
			get_viewport().set_input_as_handled()
			return
	# TAB 切换已获得加护（初始 + 殿堂）。
	if event.is_action_pressed("switch_guardian"):
		Mage.cycle_active()
		get_viewport().set_input_as_handled()
		return
	# 对话进行中由对话框优先消费输入，这里不再触发交互。
	if DialogueSystem.is_active():
		return
	if event.is_action_pressed("interact") and is_instance_valid(_interact_target):
		if _interact_target.has_method("interact"):
			_interact_target.interact()
			get_viewport().set_input_as_handled()


func _read_input() -> void:
	# 对话中和昏迷时都不接受操作。
	if DialogueSystem.is_active() or PlayerEffects.is_stunned():
		_input = Vector2.ZERO
		return
	# get_vector 的 y 轴向上为负，后面会翻回来。
	_input = Input.get_vector("move_left", "move_right", "move_up", "move_down")


## 闪避状态推进 + 输入。
func _tick_dodge(delta: float) -> void:
	_dodge_cd = maxf(0.0, _dodge_cd - delta)
	if _invuln > 0.0:
		_invuln = maxf(0.0, _invuln - delta)
	GameState.invulnerable = _invuln > 0.0
	if DialogueSystem.is_active() or PlayerEffects.is_stunned():
		return
	if Input.is_action_just_pressed("dodge") and _dodge_cd <= 0.0:
		_start_dodge()


## 按下闪避：有敌人正在攻击就处决，否则普通冲刺。
func _start_dodge() -> void:
	_dodge_cd = dodge_cooldown
	var target := _nearest_winding_enemy()
	if target != null:
		_execute(target)
		return
	# 普通闪避：朝当前移动方向冲；没输入就朝屏幕上方
	var dir: Vector3
	if PlayerEffects.swimming:
		# 侧视海洋：屏幕右 = +X，屏幕上 = +Y（上就是上、下就是下）
		dir = Vector3(_input.x, -_input.y, 0.0)
		if dir.length_squared() < 0.01:
			dir = Vector3.UP
	else:
		dir = CameraUtil.screen_right() * _input.x + CameraUtil.screen_forward() * (-_input.y)
		if dir.length_squared() < 0.01:
			dir = CameraUtil.screen_forward()
	_dodge_dir = dir.normalized()
	_dodge_timer = dodge_time
	_invuln = dodge_invuln
	GameState.invulnerable = true


## 最近的一只"正在攻击"的敌人。只认一个，按要求是离主角最近的那只。
func _nearest_winding_enemy() -> Node3D:
	var best: Node3D = null
	var best_d := execute_range
	for node in get_tree().get_nodes_in_group("enemy"):
		var e := node as Node3D
		if e == null or not e.has_method("is_winding_up") or not e.is_winding_up():
			continue
		var d := global_position.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


## 处决：瞬移到那只敌人身边，给它一记重击。**没有副作用**（不推动任何生存数值）。
func _execute(target: Node3D) -> void:
	if target.has_method("cancel_windup"):
		target.cancel_windup()

	# 瞬移到目标侧边，留出一点距离不重叠。
	# ⚠️ 必须查地形：随机森林里有河和空气墙，裸写坐标会把人传进水里/墙里（审查 M12）。
	var away := global_position - target.global_position
	if PlayerEffects.swimming:
		away.z = 0.0
	else:
		away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.RIGHT
	var spot: Variant = _safe_teleport_spot(target.global_position, away)
	if spot != null:
		global_position = spot

	var element := Mage.active_element()
	var kind: Variant = target.get("element")
	var defender: int = kind if kind != null else -1
	var label := Elements.effectiveness_label(element, defender)
	var dmg := execute_damage * PlayerEffects.zone_damage \
			* PlayerEffects.temple_damage_scale() * Elements.effectiveness(element, defender)
	var color: Variant = Elements.effectiveness_color(element, defender)
	target.take_damage(dmg, -away, 4.5, color)

	SkillRing.spawn(target.global_position, 3.8, Color(1.0, 0.92, 0.6))
	EventBus.camera_shake_requested.emit(0.55, 0.3)
	_invuln = 0.5          # 处决过程不受伤害，避免刚落地就挨打
	GameState.invulnerable = true
	_dodge_timer = 0.0
	if label != "":
		EventBus.damage_dealt.emit(target, 0.0, target.global_position)


func _apply_movement(delta: float) -> void:
	# 游泳模式（海洋侧视）：没有重力、没有地面，就在 X/Y 平面里游。
	# W = 往上游（+Y）、S = 往下潜（-Y）、A/D = 左右。
	if PlayerEffects.swimming:
		_apply_swim(delta)
		return
	# 冲刺期间保持冲刺速度，不接受输入
	if _dodge_timer > 0.0:
		_dodge_timer -= delta
		velocity.x = _dodge_dir.x * dodge_speed
		velocity.z = _dodge_dir.z * dodge_speed
		if is_on_floor():
			velocity.y = 0.0
		else:
			velocity.y -= gravity * delta
		return

	var world_dir := (CameraUtil.screen_right() * _input.x
			+ CameraUtil.screen_forward() * (-_input.y))
	if world_dir.length_squared() > 0.0:
		world_dir = world_dir.normalized()

	# 失温 → 手脚僵硬 → 走得慢。过热罚的是施法，不罚移速。
	var speed := move_speed * PlayerEffects.move_speed_scale() * (1.0 + SpellBook.bonus("speed"))
	var target := world_dir * speed
	var rate := acceleration if world_dir.length_squared() > 0.0 else friction
	velocity.x = move_toward(velocity.x, target.x, rate * delta)
	velocity.z = move_toward(velocity.z, target.z, rate * delta)

	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta


## 游泳移动：X/Y 平面，无重力；倍率仍走 PlayerEffects.move_speed_scale()（深海 ×0.55）。
func _apply_swim(delta: float) -> void:
	if _dodge_timer > 0.0:
		_dodge_timer -= delta
		velocity.x = _dodge_dir.x * dodge_speed
		velocity.y = _dodge_dir.y * dodge_speed
		velocity.z = 0.0
		return
	var swim_dir := Vector3(_input.x, -_input.y, 0.0)
	if swim_dir.length_squared() > 0.0:
		swim_dir = swim_dir.normalized()
	var speed := move_speed * PlayerEffects.move_speed_scale() * (1.0 + SpellBook.bonus("speed"))
	var target := swim_dir * speed
	var rate := acceleration if swim_dir.length_squared() > 0.0 else friction
	velocity.x = move_toward(velocity.x, target.x, rate * delta)
	velocity.y = move_toward(velocity.y, target.y, rate * delta)
	velocity.z = 0.0


## 朝向和走路动作都交给分件骨架。
func _update_rig_motion() -> void:
	if absf(_input.x) > 0.05:
		_facing_left = _input.x < 0.0
	var flat := Vector3(velocity.x, velocity.y if PlayerEffects.swimming else 0.0, velocity.z)
	if PlayerEffects.swimming:
		flat.z = 0.0
	rig.set_motion(flat.length() / maxf(move_speed, 0.001), _facing_left)


## 森林换成 Sylwen；维度主角仍按自己的 rig_sprite/元素取。
func _on_loadout_changed(_primary: MageData) -> void:
	_sync_palette()


func _on_active_changed(_active: MageData) -> void:
	_sync_palette()


func _sync_palette() -> void:
	var mage := Mage.active_mage()
	if mage == null or mage.spell == null:
		return
	var want := mage.rig_sprite
	var forest_controls := not HeroStats.active() and (
			Dimensions.current_id == Dimensions.DEFAULT_ID
			or (TempleProgress.in_temple and TempleProgress.source_dimension == "forest"))
	if forest_controls:
		# 森林唯一主角：Sylwen 的 128×128 全身帧（从圣殿面板以森林身份进圣殿也一样）。
		want = "sylwen_player"
	elif want == "" or not ResourceLoader.exists(
			"res://assets/sprites/actors/%s/idle_00.png" % want):
		want = Elements.palette_name(mage.spell.element)
	rig.set_palette(want)
	_sync_hero_tint()


## 骷髅人长成凡人的时候，整套分件染成肉色 —— 一眼就知道现在交不出手。
func _sync_hero_tint() -> void:
	if HeroStats.is_mortal():
		rig.set_tint(Color(1.45, 1.05, 1.0))
	else:
		rig.set_tint(Color.WHITE)


## 出界时给精灵上色：先叠法师的本色，再叠冷热，最后叠精神。
## 玩家应该是先"感觉不对"，再低头看条。
func _update_status_feedback() -> void:
	# 主角的身份已经由帧动画/配色表达了，这里只染状态。
	var tint := Color.WHITE
	var heat := PlayerEffects.severity(Survival.TEMPERATURE, true)
	var chill := PlayerEffects.severity(Survival.TEMPERATURE, false)
	if heat > 0.0:
		tint = tint.lerp(Color(1.35, 0.7, 0.55), heat * 0.8)
	elif chill > 0.0:
		tint = tint.lerp(Color(0.6, 0.8, 1.4), chill * 0.8)
	var collapse := PlayerEffects.severity(Survival.SANITY, false)
	if collapse > 0.0:
		tint = tint.lerp(Color(0.72, 0.6, 0.85), collapse * 0.55)
	# 昏迷时整个人发灰发暗，配合 HUD 上的提示。
	if PlayerEffects.is_stunned():
		tint = tint.lerp(Color(0.45, 0.45, 0.5), 0.7)
	rig.set_tint(tint)


## 幻影只在"崩溃"爆发的那 10 秒里出现：
## 那段时间你最强，但也最看不清自己身边有什么。
func _update_phantoms(delta: float) -> void:
	if not Statuses.is_active(Statuses.COLLAPSE):
		_phantom_timer = 0.0
		return
	_phantom_timer -= delta
	if _phantom_timer > 0.0:
		return
	_phantom_timer = phantom_interval
	Phantom.spawn(get_tree().current_scene, global_position, 1.0)


func _on_interact_area_entered(area: Area3D) -> void:
	if not area.has_method("interact"):
		return
	_interact_target = area as Node3D
	EventBus.interact_target_changed.emit(_interact_target)


func _on_interact_area_exited(area: Area3D) -> void:
	if area != _interact_target:
		return
	_interact_target = null
	EventBus.interact_target_changed.emit(null)



## 调试用（F10）：列出 current_scene 下所有会飘的 3D 节点（MeshInstance3D /
## Sprite3D / Label3D —— 斩击、扩散圈、幻影、飘字都属于这一类），
## 并标出离主角超过 4 米的“游离节点”。
func _dump_suspect_fx() -> void:
	print("========== FX DUMP (F10) ==========")
	print("主角位置 %s" % str(global_position))
	var total := 0
	var far := 0
	for child in get_tree().current_scene.get_children():
		var node := child as Node3D
		if node == null:
			continue
		if not (child is MeshInstance3D or child is Sprite3D or child is Label3D):
			continue
		var distance := node.global_position.distance_to(global_position)
		if distance > 4.0:
			far += 1
		print("  [%s] %s  位置=%s  距主角=%.2fm  缩放=%s  分组=%s" % [
				"远" if distance > 4.0 else "近", child.get_class(),
				str(node.global_position), distance, str(node.scale),
				str(child.get_groups())])
		total += 1
	print("  场上斩击节点(fx_slash)=%d  近战表现(fx_melee)=%d" % [
			get_tree().get_nodes_in_group("fx_slash").size(),
			get_tree().get_nodes_in_group("fx_melee").size()])
	print("========== FX DUMP END：共 %d 个，其中 >4m 的 %d 个 ==========" % [total, far])


## 处决瞬移的落点：从近到远试几个距离，取第一个能站的地方；都不行就不瞬移。
func _safe_teleport_spot(origin: Vector3, away: Vector3) -> Variant:
	var level := get_tree().get_first_node_in_group("level")
	if level == null or not (level.has_method("is_passable") or level.has_method("is_walkable")):
		return origin + away * 1.2
	var check: Callable = level.is_passable if level.has_method("is_passable") else level.is_walkable
	for dist in [1.2, 0.9, 0.6]:
		var p: Vector3 = origin + away * dist
		if check.call(p):
			return p
	return null
