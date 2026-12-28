extends Node3D
## 固定角度俯视相机。
##
## 结构：CameraRig（负责跟人和朝向）+ 子节点 Camera3D（负责距离和 FOV）。
## 想调视角只改 pitch / yaw —— 但注意所有精灵都是按这个角度画的，
## 中途大改等于重画美术，所以定下来之后就少动。

@export_group("角度")
@export var pitch: float = -45.0
@export var yaw: float = -45.0
@export var distance: float = 20.0
@export var camera_fov: float = 38.0

@export_group("跟随")
@export var target_path: NodePath
@export var follow_speed: float = 9.0
## 观察点相对目标的偏移（世界坐标）。圣殿用它在正对中殿轴线的机位里把视线往前（北）压一点，
## 免得北侧的 BOSS 被顶部 HUD 横幅/血条挡住；其它关卡保持 (0,0,0)。
@export var follow_offset: Vector3 = Vector3.ZERO

@export_group("缩放")
@export var zoom_step: float = 1.5
@export var zoom_min: float = 8.0
@export var zoom_max: float = 32.0

@onready var camera: Camera3D = $Camera3D

var _target: Node3D = null
var _shake: float = 0.0
var _shake_decay: float = 0.0


func _ready() -> void:
	rotation_degrees = Vector3(pitch, yaw, 0.0)
	camera.fov = camera_fov
	camera.position = Vector3(0.0, 0.0, distance)

	if target_path != NodePath():
		_target = get_node_or_null(target_path) as Node3D
	EventBus.player_spawned.connect(_on_player_spawned)
	EventBus.camera_shake_requested.connect(_on_shake_requested)


func _physics_process(delta: float) -> void:
	if is_instance_valid(_target):
		var desired := _target.global_position + follow_offset
		# 用指数平滑，跟随速度不受帧率影响。
		global_position = global_position.lerp(desired, 1.0 - exp(-follow_speed * delta))

	if _shake > 0.0:
		_shake = maxf(0.0, _shake - _shake_decay * delta)
		camera.position = Vector3(0.0, 0.0, distance) \
				+ Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * _shake
	else:
		camera.position = Vector3(0.0, 0.0, distance)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var button := (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_WHEEL_UP:
			_set_distance(distance - zoom_step)
		elif button == MOUSE_BUTTON_WHEEL_DOWN:
			_set_distance(distance + zoom_step)


func _set_distance(value: float) -> void:
	distance = clampf(value, zoom_min, zoom_max)


func _on_player_spawned(player: Node3D) -> void:
	if not is_instance_valid(_target):
		_target = player
		global_position = player.global_position


func _on_shake_requested(strength: float, duration: float) -> void:
	_shake = maxf(_shake, strength)
	_shake_decay = strength / maxf(duration, 0.01)
