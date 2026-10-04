class_name CharacterRig
extends Node3D
## 单张立绘角色。
##
## 走的是"整张精灵"方案：角色就是从参考图描出来的那张图，
## 所以画质直接等于参考图。代价是没有分件，腿和手不能单独动，
## 动作只能靠整体位移和形变。
##
## 朝向由整个 Rig 负责（跟着相机走），Body 自己不开 billboard ——
## 开了的话节点自身的旋转和缩放会被着色器丢掉，整体倾斜和压扁就做不了。
##
## 立绘路径：assets/sprites/hero/<属性>.png

const ART_DIR := "res://assets/sprites/hero"
## 拆分后的身体和脚放在这里
const PART_DIR := "res://assets/sprites/hero_parts"
## 两只脚左右分开多少像素
const FOOT_SPREAD := 0.075   # 两只脚各离中轴多少世界单位
## 一整只脚（小腿+鞋）占角色身高的比例
const FOOT_HEIGHT_RATIO := 0.16
const FALLBACK := "fire"
## 角色在世界里的高度。
const HEIGHT := 1.56
## 攻击时整体前倾的时长。
const ATTACK_TIME := 0.3

@onready var body: Sprite3D = $Body
@onready var foot_back: Sprite3D = $FootBack
@onready var foot_front: Sprite3D = $FootFront

var _basis: Basis = Basis()
var _palette: String = ""
var _phase: float = 0.0
var _motion: float = 0.0
var _attack: float = 0.0
var _flip: bool = false
var _foot_base_y: float = 0.0


func _ready() -> void:
	set_palette(FALLBACK)
	_follow_camera()


func _process(delta: float) -> void:
	_follow_camera()
	_animate(delta)


## 换一张立绘。名字对应 assets/sprites/hero/ 下的文件。
func set_palette(palette: String) -> void:
	if palette == _palette and body.texture != null:
		return
	var path := "%s/%s.png" % [ART_DIR, palette]
	if not ResourceLoader.exists(path):
		path = "%s/%s.png" % [ART_DIR, FALLBACK]
		palette = FALLBACK
	_palette = palette
	# 身体优先用"擦掉脚"的拆分版，没有才退回整张立绘。
	# 脚是独立贴图 —— 之前这里漏了给 foot.texture 赋值，
	# 没有贴图的 Sprite3D 什么都不画，所以脚一直看不见。
	var body_path := "%s/%s_body.png" % [PART_DIR, palette]
	var foot_path := "%s/%s_foot.png" % [PART_DIR, palette]
	var has_parts := ResourceLoader.exists(body_path) and ResourceLoader.exists(foot_path)
	body.texture = load(body_path) if has_parts else load(path)
	var tex_h: float = body.texture.get_height()
	# pixel_size 让角色在世界里正好 HEIGHT 高；offset 把底边对到脚底
	body.pixel_size = HEIGHT / tex_h
	body.offset = Vector2(0.0, tex_h * 0.5)

	# 脚：按世界高度反算 pixel_size，底边对到地面
	foot_back.visible = has_parts
	foot_front.visible = has_parts
	if has_parts:
		for foot in [foot_back, foot_front]:
			foot.texture = load(foot_path)
			var fh: float = foot.texture.get_height()
			foot.pixel_size = (HEIGHT * FOOT_HEIGHT_RATIO) / fh
			foot.offset = Vector2(0.0, fh * 0.5)
	_foot_base_y = 0.0
	_place_feet(0.0)


## 0 = 站住，1 = 全速跑。
func set_motion(amount: float, face_left: bool) -> void:
	_motion = clampf(amount, 0.0, 1.4)
	_flip = face_left
	body.flip_h = face_left


func set_tint(color: Color) -> void:
	body.modulate = color


## 两只脚交替。step 在 -1..1 之间摆。
func _place_feet(step: float) -> void:
	var dir := -1.0 if _flip else 1.0
	var reach := FOOT_SPREAD * 1.6 * _motion
	foot_back.position = Vector3(
		-FOOT_SPREAD - step * reach * dir,
		_foot_base_y + maxf(0.0, -step) * 0.05 * _motion, 0.0)
	foot_front.position = Vector3(
		FOOT_SPREAD + step * reach * dir,
		_foot_base_y + maxf(0.0, step) * 0.05 * _motion, 0.0)
	foot_back.flip_h = _flip
	foot_front.flip_h = _flip


func _px(v: float) -> float:
	return v * (HEIGHT / maxf(body.texture.get_height(), 1.0)) if body.texture else 0.0


func facing_left() -> bool:
	return _flip


## 攻击时整体前倾一下。武器是画在图里的，所以倾斜就等于挥动。
func play_attack() -> void:
	_attack = ATTACK_TIME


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


func _animate(delta: float) -> void:
	# 站住时缓慢呼吸，走起来频率跟着速度
	var rate := lerpf(1.8, 9.0, _motion)
	_phase += delta * rate

	var bob := absf(sin(_phase)) * 0.055 * _motion + sin(_phase) * 0.012
	# 落地那一下压扁一点，走起来才有重量
	var squash := 1.0 - 0.07 * _motion * maxf(0.0, -cos(_phase * 2.0))
	body.position = Vector3(0.0, bob, 0.0)
	body.scale = Vector3(1.0 + (1.0 - squash) * 0.6, squash, 1.0)

	if _attack > 0.0:
		_attack = maxf(0.0, _attack - delta)
		var k := 1.0 - _attack / ATTACK_TIME
		var lean := lerpf(-0.24, 0.28, k)
		body.rotation.z = lean * (-1.0 if _flip else 1.0)
	else:
		body.rotation.z = 0.0
