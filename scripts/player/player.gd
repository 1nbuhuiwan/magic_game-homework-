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

## 精神崩溃时，平均多久看到一次幻影（严重程度越高越频繁）。
@export var phantom_interval: float = 2.6

@onready var rig: CharacterRig = $Rig
@onready var interact_area: Area3D = $InteractArea

var _input: Vector2 = Vector2.ZERO
var _interact_target: Node3D = null
var _phantom_timer: float = 0.0
var _facing_left: bool = false


func _ready() -> void:
	interact_area.area_entered.connect(_on_interact_area_entered)
	interact_area.area_exited.connect(_on_interact_area_exited)
	Mage.loadout_changed.connect(_on_loadout_changed)
	_on_loadout_changed(Mage.primary, Mage.blessing)
	EventBus.player_spawned.emit(self)


func _physics_process(delta: float) -> void:
	_read_input()
	_apply_movement(delta)
	move_and_slide()
	_update_rig_motion()
	_update_status_feedback()


func _process(delta: float) -> void:
	_update_phantoms(delta)


func _unhandled_input(event: InputEvent) -> void:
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


func _apply_movement(delta: float) -> void:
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


## 朝向和走路动作都交给分件骨架。
func _update_rig_motion() -> void:
	if absf(_input.x) > 0.05:
		_facing_left = _input.x < 0.0
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	rig.set_motion(flat.length() / maxf(move_speed, 0.001), _facing_left)


## 主法师换了，整套分件贴图跟着换。
func _on_loadout_changed(primary: MageData, _blessing: MageData) -> void:
	if primary == null or primary.spell == null:
		return
	rig.set_palette(Elements.palette_name(primary.spell.element))


## 出界时给精灵上色：先叠法师的本色，再叠冷热，最后叠精神。
## 玩家应该是先"感觉不对"，再低头看条。
func _update_status_feedback() -> void:
	# 主法师的身份已经由分件配色表达了，这里只染状态。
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
