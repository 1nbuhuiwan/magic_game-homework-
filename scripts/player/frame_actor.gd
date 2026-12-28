class_name FrameActor
extends Node3D
## 全身帧角色（美术标准 v2 / 2026-11-16 起）。
##
## 美术在 assets/sprites/actors/<id>/ 下，每套动作是若干张单帧 PNG：
##     idle_00..03   呼吸，循环
##     walk_00..05   原地踏步，循环
##     attack_00..04 单次，末帧回到 idle 第 1 帧
##     death_00..05  单次，停在最后一帧
## 播放帧率 **15 FPS**（美术标准第 2 节：15 FPS 是播放帧率，不是每动作 15 张）。
##
## 方法名和旧的 CharacterRig 保持一致，player.gd 那边基本不用改：
##     set_palette() / set_motion() / play_attack() / set_tint() / facing_left()
##
## 用法：把 player.tscn 里 Rig 节点的脚本换成 FrameActor，
## 删掉原来那 7 个分件 Sprite3D（FrameActor 自己建一个 billboard）。

const ACTOR_DIR := "res://assets/sprites/actors"
const FALLBACK := "fire"

## 角色在世界里的高度（64 画布）。
const HEIGHT := 1.56
## 画布边长。
const CANVAS := 64.0
## 播放帧率。
const FPS := 15
## 循环的动作。
const LOOPING := ["idle", "walk"]

var _sprite: AnimatedSprite3D
var _frames: SpriteFrames
var _id := ""
var _flip := false
## 素材本身朝左时为 true（当前 Sylwen 试装素材朝右，保持 false；仅素材朝左的角色才设 true）。
var _art_faces_left := false
var _motion := 0.0
var _attack := 0.0
var _dying := false
var _basis: Basis = Basis()
var _pixel := HEIGHT / CANVAS


func _ready() -> void:
	_sprite = AnimatedSprite3D.new()
	_sprite.name = "Sprite"
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.alpha_cut = Sprite3D.ALPHA_CUT_DISCARD
	_sprite.alpha_scissor_threshold = 0.5
	_sprite.double_sided = true
	_sprite.shaded = false
	add_child(_sprite)
	_frames = SpriteFrames.new()
	_sprite.sprite_frames = _frames
	set_palette(FALLBACK)
	_follow_camera()


func _process(delta: float) -> void:
	_follow_camera()
	_tick(delta)


## 当前角色 id（测试/调试用）。
func actor_id() -> String:
	return _id


## 换角色。id 对应 assets/sprites/actors/<id>/。
func set_palette(id: String) -> void:
	if id == _id or _frames == null:
		return
	var dir := "%s/%s" % [ACTOR_DIR, id]
	if not ResourceLoader.exists("%s/idle_00.png" % dir):
		dir = "%s/%s" % [ACTOR_DIR, FALLBACK]
		id = FALLBACK
	_id = id
	# 骷髅人原画朝左，其余素材朝右；按回退后的 id 判定，换角色时自然恢复。
	_art_faces_left = id == "skeleton"
	_sprite.flip_h = _flip != _art_faces_left

	_frames.clear_all()
	for action in ["idle", "walk", "attack", "death"]:
		_frames.add_animation(action)
		_frames.set_animation_speed(action, FPS)
		_frames.set_animation_loop(action, action in LOOPING)
		var files := _list_frames(dir, action)
		for f in files:
			_frames.add_frame(action, load(f))
		if _frames.get_frame_count(action) == 0:
			# 这套动作缺失就退回 idle，至少别播空动画
			for i in _frames.get_frame_count("idle"):
				_frames.add_frame(action, _frames.get_frame_texture("idle", i))

	# 画布大小可能不同（BOSS 128），按第一帧的实际尺寸算脚底偏移
	var tex := _frames.get_frame_texture("idle", 0)
	if tex:
		var px := HEIGHT / float(tex.get_height())
		_pixel = px
		# 脚底在贴图最后一行 → 把贴图往上抬半张画布再减 1px
		_sprite.pixel_size = px
		_sprite.offset = Vector2(0.0, tex.get_height() * 0.5 - 1.0)
	_sprite.play("idle")


## 移动时播 walk，静止播 idle。
func set_motion(amount: float, face_left: bool) -> void:
	_motion = clampf(amount, 0.0, 1.4)
	_flip = face_left
	# 素材朝左时，逻辑朝左 = 不翻转；逻辑朝右 = 翻转。
	_sprite.flip_h = face_left != _art_faces_left
	if _dying or _attack > 0.0:
		return
	if _motion > 0.05:
		_play("walk")
	else:
		_play("idle")


## 整体染色（受击、变身等）。
func set_tint(color: Color) -> void:
	if _sprite:
		_sprite.modulate = color


func facing_left() -> bool:
	return _flip


## 播一次攻击。
func play_attack() -> void:
	if _dying:
		return
	_attack = ATTACK_TIME
	_play("attack")


## 播一次死亡，停在最后一帧。
func play_death() -> void:
	if _dying:
		return
	_dying = true
	_attack = 0.0
	_play("death")


const ATTACK_TIME := 0.333      # attack 5 帧 / 15 FPS


func _tick(delta: float) -> void:
	if _attack > 0.0:
		_attack = maxf(0.0, _attack - delta)
		if _attack <= 0.0 and not _dying:
			_play("walk" if _motion > 0.05 else "idle")


func _play(action: String) -> void:
	if _sprite and _sprite.animation != action:
		_sprite.play(action)


## 列出某套动作的帧文件（按编号排序）。
## 注意：同一目录下还有 <action>.png（横条 sheet），要排除。
func _list_frames(dir_path: String, action: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	var names := dir.get_files()
	names.sort()
	var prefix := action + "_"
	for n in names:
		if n.begins_with(prefix) and n.ends_with(".png"):
			out.append("%s/%s" % [dir_path, n])
	return out


func _follow_camera() -> void:
	var cam := CameraUtil.get_camera()
	if cam == null:
		return
	var basis := cam.global_transform.basis
	if basis == _basis:
		return
	_basis = basis
	var t := global_transform
	t.basis = basis
	global_transform = t
