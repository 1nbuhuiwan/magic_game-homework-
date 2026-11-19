# SylwenRig - runtime skeletal player for the bindable Sylwen sprite.
#
# Reads rig.json (the neutral skeleton description shipped next to this file)
# and builds a real bone hierarchy at runtime: one Sprite2D per slot, driven
# by the bone transforms. Supports arbitrary blend between clips.
#
# Setup (Godot 4):
#   1. Add a Node2D to the scene, attach this script.
#   2. Set "Rig Json" to res://assets/sprites/actors/sylwen/rig/rig.json
#      (or call play_character() from your own spawner).
#   3. Call play("idle") / play("walk") / play("attack").
#
# Coordinate convention of rig.json:
#   64x64 canvas, y DOWN, origin at the top-left corner,
#   baseline_y = 63 (feet), axis_x = 32 (character centre).
#   The script places the canvas so that the feet land on the node origin.
#
# Sprite coordinates are already canvas-sized (a 4x6 thigh PNG is 4x6 pixels),
# so the whole rig scales with the "Zoom" export.

extends Node2D

const RigJsonPath := "res://assets/sprites/actors/sylwen/rig/rig.json"
const PartsDir := "res://assets/sprites/actors/sylwen/rig/parts"

@export var rig_json_path: String = RigJsonPath
@export var parts_dir: String = PartsDir
@export var zoom: float = 1.0
## Discrete stepping reproduces the baked PNG frames exactly.
## Turn on for smooth interpolated playback between clips.
@export var smooth: bool = false
@export var autoplay: String = "idle"

var _rig: Dictionary = {}
var _bones: Array = []
var _bone_by_name: Dictionary = {}
var _slots: Array = []
var _clips: Dictionary = {}

var _sprites: Dictionary = {}      # slot name -> Sprite2D
var _canvas: Node2D

var _clip: String = ""
var _time: float = 0.0
var _playing: bool = false
var _loop: bool = true
var _fps: float = 15.0
var _frame_count: int = 1

# ------------------------------------------------------------------ setup
func _ready() -> void:
	build_character()

func build_character() -> bool:
	var txt := ""
	if FileAccess.file_exists(rig_json_path):
		txt = FileAccess.get_file_as_string(rig_json_path)
	else:
		push_error("SylwenRig: rig.json not found at " + rig_json_path)
		return false

	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("SylwenRig: rig.json is not a valid JSON object")
		return false

	_rig = parsed
	_bones = _rig.get("bones", [])
	_slots = _rig.get("slots", [])
	_clips = {}
	for c in _rig.get("clips", []):
		_clips[c.get("name", "")] = c

	_bone_by_name.clear()
	for b in _bones:
		_bone_by_name[b.get("name", "")] = b

	# canvas node: canvas (0,0) -> (-axis_x, -baseline_y) so the feet sit
	# on this node's origin.
	var axis_x := float(_rig.get("axis_x", 32))
	var baseline_y := float(_rig.get("baseline_y", 63))
	_canvas = Node2D.new()
	_canvas.name = "Canvas"
	_canvas.position = Vector2(-axis_x, -baseline_y)
	_canvas.scale = Vector2(zoom, zoom)
	add_child(_canvas)

	# one sprite per slot, children added in slot order = back to front
	_sprites.clear()
	for s in _slots:
		var file_path: String = s.get("file", "")
		var region := file_path.get_file()
		var tex_path := parts_dir.path_join(region)
		if not ResourceLoader.exists(tex_path):
			# fall back to the location of rig.json
			tex_path = rig_json_path.get_base_dir().path_join(file_path)
		var tex := load(tex_path)
		if tex == null:
			push_warning("SylwenRig: missing texture " + tex_path)
			continue
		var spr := Sprite2D.new()
		spr.name = s.get("name", "slot")
		spr.texture = tex
		spr.centered = false
		spr.offset = Vector2.ZERO
		_canvas.add_child(spr)
		_sprites[s.get("name", "")] = spr

	if autoplay != "" and _clips.has(autoplay):
		play(autoplay)
	return true

# ------------------------------------------------------------------ playback
func play(clip_name: String, restart: bool = true) -> void:
	if not _clips.has(clip_name):
		push_warning("SylwenRig: unknown clip " + clip_name)
		return
	if _clip == clip_name and not restart:
		return
	_clip = clip_name
	var c: Dictionary = _clips[clip_name]
	_fps = float(c.get("fps", 15))
	_loop = bool(c.get("loop", true))
	_frame_count = maxi(1, int(c.get("frames", 1)))
	_time = 0.0
	_playing = true
	apply_frame(0)

func stop() -> void:
	_playing = false

func _process(delta: float) -> void:
	if not _playing or _clip == "":
		return
	_time += delta
	var frame_f := _time * _fps
	if _loop:
		frame_f = fmod(frame_f, float(_frame_count))
	elif frame_f >= float(_frame_count):
		frame_f = float(_frame_count) - 0.0001
		_playing = false
	if smooth:
		apply_frame_interpolated(frame_f)
	else:
		apply_frame(int(floor(frame_f)))

# ------------------------------------------------------------------ sampling
func _frame_keys(frame_index: int) -> Dictionary:
	var c: Dictionary = _clips[_clip]
	var keys: Array = c.get("keys", [])
	if keys.is_empty():
		return {}
	if frame_index < 0:
		frame_index = 0
	if frame_index >= keys.size():
		frame_index = keys.size() - 1
	return keys[frame_index]

func _bone_delta(bone_name: String, frame_keys: Dictionary) -> Vector3:
	# returns (rotation degrees, dx, dy) for this bone in this frame
	if frame_keys.has(bone_name):
		var v: Dictionary = frame_keys[bone_name]
		return Vector3(float(v.get("rot", 0.0)), float(v.get("dx", 0.0)), float(v.get("dy", 0.0)))
	return Vector3.ZERO

func apply_frame(frame_index: int) -> void:
	var keys := _frame_keys(frame_index)
	for b in _bones:
		var name: String = b.get("name", "")
		var d := _bone_delta(name, keys)
		_set_bone_transform(name, d.x, d.y, d.z, keys)

func apply_frame_interpolated(frame_f: float) -> void:
	var i0 := int(floor(frame_f))
	var i1 := i0 + 1
	var t := frame_f - float(i0)
	var c: Dictionary = _clips[_clip]
	var total: int = maxi(1, int(c.get("frames", 1)))
	if _loop:
		i1 = i1 % total
	else:
		i1 = mini(i1, total - 1)
	var k0 := _frame_keys(i0)
	var k1 := _frame_keys(i1)
	for b in _bones:
		var name: String = b.get("name", "")
		var d0 := _bone_delta(name, k0)
		var d1 := _bone_delta(name, k1)
		_set_bone_transform(name,
			lerpf(d0.x, d1.x, t),
			lerpf(d0.y, d1.y, t),
			lerpf(d0.z, d1.z, t),
			k0, k1, t)

# ------------------------------------------------------------------ transforms
func _set_bone_transform(bone_name: String, rot_deg: float, dx: float, dy: float,
		k0: Dictionary = {}, k1: Dictionary = {}, t: float = 0.0) -> void:
	var world := _bone_world_transform(bone_name, rot_deg, dx, dy, k0, k1, t)
	# every slot owned by this bone follows the same world transform
	for s in _slots:
		if s.get("bone", "") != bone_name:
			continue
		var slot_name: String = s.get("name", "")
		var spr: Sprite2D = _sprites.get(slot_name)
		if spr == null:
			continue
		var pivot_px := Vector2(
			float(s.get("pivot", [0.5, 0.5])[0]) * float(s.get("size", [1, 1])[0]),
			float(s.get("pivot", [0.5, 0.5])[1]) * float(s.get("size", [1, 1])[1]))
		# rig.json "offset" is the part's top-left corner in canvas space,
		# so the pivot pixel sits at offset + pivot_px.
		var anchor := Vector2(float(s.get("offset", [0, 0])[0]), float(s.get("offset", [0, 0])[1])) + pivot_px
		var aw := world * anchor
		spr.transform = Transform2D(world.get_rotation(), aw - world.basis_xform(pivot_px))

func _bone_world_transform(bone_name: String, rot_deg: float, dx: float, dy: float,
		k0: Dictionary, k1: Dictionary, t: float) -> Transform2D:
	var b: Dictionary = _bone_by_name.get(bone_name, {})
	var pivot := Vector2(float(b.get("pivot", [0, 0])[0]), float(b.get("pivot", [0, 0])[1]))
	var parent: String = b.get("parent", "")
	var parent_world := Transform2D.IDENTITY
	if parent != "":
		var pd0 := _bone_delta(parent, k0)
		var pd1 := _bone_delta(parent, k1)
		parent_world = _bone_world_transform(parent,
			lerpf(pd0.x, pd1.x, t), lerpf(pd0.y, pd1.y, t), lerpf(pd0.z, pd1.z, t),
			k0, k1, t)
	var rad := deg_to_rad(rot_deg)
	# local(v) = R * (v - pivot) + pivot + delta
	# Godot composes right-to-left, so the pure translation goes last.
	var local := Transform2D(0.0, pivot + Vector2(dx, dy)) \
		* Transform2D(rad, Vector2.ZERO) \
		* Transform2D(0.0, -pivot)
	return parent_world * local

# ------------------------------------------------------------------ facing
## Flip the whole rig horizontally (used when the player faces left).
func set_facing_right(is_right: bool) -> void:
	if _canvas == null:
		return
	_canvas.scale.x = absf(zoom) * (1.0 if is_right else -1.0)
