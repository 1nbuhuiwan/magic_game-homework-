extends Node
## 画面预览工具。
##
## 跑一遍游戏，按不同相机俯角各截一张图存到 docs/，用来快速比较视角。
## 用法：Godot --path . res://tools/capture_preview.tscn
## 想比较别的角度，改下面的 PITCHES 再跑一次。

const PITCHES: Array[float] = [-45.0, -30.0]
const SETTLE_FRAMES := 50

var _main: Node = null
var _rig: Node3D = null
var _base_yaw: float = 0.0
var _frames: int = 0
var _shot: int = 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs"))
	_main = load("res://scenes/main.tscn").instantiate()
	add_child(_main)


func _process(_delta: float) -> void:
	if _rig == null:
		_rig = _main.get_node_or_null("CameraRig") as Node3D
		if _rig != null:
			_base_yaw = _rig.rotation_degrees.y

	_frames += 1
	if _frames < SETTLE_FRAMES:
		return
	_frames = 0

	if _shot >= PITCHES.size():
		get_tree().quit()
		return

	var pitch := PITCHES[_shot]
	if _rig != null:
		_rig.rotation_degrees = Vector3(pitch, _base_yaw, 0.0)
	get_viewport().get_texture().get_image().save_png("res://docs/screenshots/pitch_%d.png" % int(pitch))
	print("captured pitch %s" % pitch)
	_shot += 1
