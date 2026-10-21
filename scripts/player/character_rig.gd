class_name CharacterRig
extends Node3D
## 分件角色。
##
## 美术在 assets/sprites/parts/<属性>/ 下，四个部件全用 64x64 画布
## （见 docs/美术标准.md），所以拼装时不用换算坐标 —— 每个部件只要
## 把自己的关节行对到正确高度就行。
##
## 朝向由整个 Rig 跟着相机走；各部件自己不开 billboard，
## 否则节点自身的旋转会被着色器丢掉，腿就摆不动了。

const PART_DIR := "res://assets/sprites/parts"
const FALLBACK := "fire"

## 角色在世界里的高度。
const HEIGHT := 1.56
## 画布边长（所有部件统一 64）。
const CANVAS := 64.0
## 攻击动作的时长。
const ATTACK_TIME := 0.3

## 动画风格。**这是视角决定的，不是喜好问题。**
##
## FRONT = 角色画的是正面（当前美术）：
##   正面视角下绕关节旋转四肢会变成"劈叉"，所以腿只能竖直交替抬起（原地踏步）。
## SIDE  = 角色画的是 3/4 侧视：
##   这时绕胯/肩旋转才是"前后摆"，才是真正的迈步和挥臂。
##
## 将来美术换成 3/4 侧视，把 ANIM_STYLE 改成 SIDE 就切回骨骼式动作，
## 其余逻辑不用动。规范在 docs/美术标准.md。
enum AnimStyle { FRONT, SIDE }
const ANIM_STYLE: AnimStyle = AnimStyle.FRONT

## 各关节在 64x64 画布上的行号（美术标准里定死的）。
const ROW_HAT := 22.0
const ROW_HEAD := 34.0
const ROW_TORSO := 54.0
const ROW_SHOULDER := 38.0
const ROW_HIP := 52.0
## 两条腿各离中轴多少像素。
const LEG_SPREAD := 6.0
## 两条手臂各离中轴多少像素（手臂贴图画在画布正中，所以靠位置分开）
const ARM_SPREAD := 11.0

@onready var leg_back: Sprite3D = $LegBack
@onready var leg_front: Sprite3D = $LegFront
@onready var torso: Sprite3D = $Torso
@onready var head: Sprite3D = $Head
@onready var hat: Sprite3D = $Hat
@onready var arm_back: Sprite3D = $ArmBack
@onready var arm_front: Sprite3D = $ArmFront

var _parts: Array[Sprite3D] = []
var _basis: Basis = Basis()
var _palette: String = ""
var _phase: float = 0.0
var _motion: float = 0.0
var _attack: float = 0.0
var _flip: bool = false
var _floating: bool = false
var _pixel: float = HEIGHT / CANVAS


func _ready() -> void:
	_parts = [leg_back, leg_front, arm_back, torso, head, hat, arm_front]
	set_palette(FALLBACK)
	_follow_camera()


func _process(delta: float) -> void:
	_follow_camera()
	_animate(delta)


func set_palette(palette: String) -> void:
	if palette == _palette:
		return
	var dir := "%s/%s" % [PART_DIR, palette]
	if not ResourceLoader.exists("%s/torso.png" % dir):
		dir = "%s/%s" % [PART_DIR, FALLBACK]
		palette = FALLBACK
	_palette = palette

	# 帽子：新规范并进头里了；旧素材帽子是单独的，两个都兼容
	var hat_path := "%s/hat.png" % dir
	if ResourceLoader.exists(hat_path):
		hat.texture = load(hat_path)
		hat.visible = true
	else:
		hat.visible = false
	# 手臂：新规范单独出图，才能挥动。没有就说明手臂还在躯干里
	var arm_path := "%s/arm.png" % dir
	var has_arm := ResourceLoader.exists(arm_path)
	arm_back.visible = has_arm
	arm_front.visible = has_arm
	if has_arm:
		arm_back.texture = load(arm_path)
		arm_front.texture = load(arm_path)
	head.texture = load("%s/head.png" % dir)
	torso.texture = load("%s/torso.png" % dir)
	leg_front.texture = load("%s/leg_l.png" % dir)
	leg_back.texture = load("%s/leg_r.png" % dir)

	# 所有部件共用一套像素尺寸和画布坐标，只差关节高度
	for part in _parts:
		part.pixel_size = _pixel
		part.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		part.alpha_cut = 1
	# offset 把关节行对到节点原点（画布中心是第 32 行）
	hat.offset = Vector2(0.0, ROW_HAT - CANVAS * 0.5)
	head.offset = Vector2(0.0, ROW_HEAD - CANVAS * 0.5)
	torso.offset = Vector2(0.0, ROW_TORSO - CANVAS * 0.5)
	arm_back.offset = Vector2(0.0, ROW_SHOULDER - CANVAS * 0.5)
	arm_front.offset = Vector2(0.0, ROW_SHOULDER - CANVAS * 0.5)
	leg_front.offset = Vector2(0.0, ROW_HIP - CANVAS * 0.5)
	leg_back.offset = Vector2(0.0, ROW_HIP - CANVAS * 0.5)
	# 左右腿各偏一点，站姿才分得开
	leg_front.position = Vector3(_px(LEG_SPREAD), _joint(ROW_HIP), 0.0)
	arm_front.position = Vector3(_px(ARM_SPREAD), _joint(ROW_SHOULDER), 0.0)
	arm_back.position = Vector3(_px(-ARM_SPREAD), _joint(ROW_SHOULDER), 0.0)
	leg_back.position = Vector3(_px(-LEG_SPREAD), _joint(ROW_HIP), 0.0)
	torso.position = Vector3(0.0, _joint(ROW_TORSO), 0.0)
	head.position = Vector3(0.0, _joint(ROW_HEAD), 0.0)
	hat.position = Vector3(0.0, _joint(ROW_HAT), 0.0)


func set_motion(amount: float, face_left: bool) -> void:
	_motion = clampf(amount, 0.0, 1.4)
	_flip = face_left
	for part in _parts:
		part.flip_h = face_left


func set_tint(color: Color) -> void:
	for part in _parts:
		part.modulate = color


## 悬空姿势：腿收起来、手臂张开 —— 一眼看出不是站在地上。
func set_floating(on: bool) -> void:
	_floating = on


func facing_left() -> bool:
	return _flip


func play_attack() -> void:
	_attack = ATTACK_TIME


## 画布行号 → 离脚底的世界高度。
func _joint(row: float) -> float:
	return (CANVAS - row) * _pixel


func _px(v: float) -> float:
	return v * _pixel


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
	var rate := lerpf(1.8, 9.0, _motion)
	_phase += delta * rate
	var swing := sin(_phase)
	var dir := -1.0 if _flip else 1.0

	# 身体起伏：两种风格共用
	var bob := absf(swing) * 0.045 * _motion + sin(_phase) * 0.008
	var squash := 1.0 - 0.05 * _motion * maxf(0.0, -cos(_phase * 2.0))

	if ANIM_STYLE == AnimStyle.FRONT:
		_animate_front(swing, bob)
	else:
		_animate_side(swing, dir, bob)
	if _floating:
		_apply_float_pose(bob)

	# 上半身跟着起伏（两种风格共用）
	for part in [torso, head, hat]:
		if part.visible:
			var base := _joint(ROW_TORSO if part == torso
					else (ROW_HEAD if part == head else ROW_HAT))
			part.position.y = base + bob
			part.scale = Vector3(1.0 + (1.0 - squash) * 0.5, squash, 1.0)

	if _attack > 0.0:
		_attack = maxf(0.0, _attack - delta)
		_play_attack_pose(1.0 - _attack / ATTACK_TIME, dir, bob)
	else:
		for part in [torso, head, hat]:
			if part.visible:
				part.rotation.z = 0.0


## 正面视角：腿竖直交替抬起（原地踏步），不旋转。
## 正面画斜着转腿会让两条腿朝两边劈开，那是错的。
func _animate_front(swing: float, bob: float) -> void:
	var lift := 0.06 * _motion
	var hip := _joint(ROW_HIP)
	leg_front.position = Vector3(_px(LEG_SPREAD), hip + maxf(0.0, swing) * lift, 0.0)
	leg_back.position = Vector3(_px(-LEG_SPREAD), hip + maxf(0.0, -swing) * lift, 0.0)
	leg_front.rotation.z = 0.0
	leg_back.rotation.z = 0.0
	# 手臂跟着身体起伏，另外自己再轻轻抬一点，别像两根棍子
	var shoulder := _joint(ROW_SHOULDER) + bob
	if arm_front.visible:
		arm_front.position.y = shoulder - maxf(0.0, swing) * 0.02
		arm_front.rotation.z = 0.0
		arm_back.position.y = shoulder - maxf(0.0, -swing) * 0.02
		arm_back.rotation.z = 0.0


## 悬空：腿收上去、手臂往外张，配合整体抬升就是"飘着"。
## 正面视角不要转四肢（会劈叉），只用位移。
func _apply_float_pose(bob: float) -> void:
	var hip := _joint(ROW_HIP)
	var sway := sin(_phase * 0.7) * 0.02
	leg_front.position = Vector3(_px(LEG_SPREAD + 1.5), hip + 0.14 + sway, 0.0)
	leg_back.position = Vector3(_px(-LEG_SPREAD - 1.5), hip + 0.11 - sway, 0.0)
	if arm_front.visible:
		var shoulder := _joint(ROW_SHOULDER) + bob
		arm_front.position = Vector3(_px(ARM_SPREAD + 2.0), shoulder + 0.06, 0.0)
		arm_back.position = Vector3(_px(-ARM_SPREAD - 2.0), shoulder + 0.06, 0.0)


## 3/4 侧视：绕胯/肩旋转，真正的迈步和摆臂。
func _animate_side(swing: float, dir: float, bob: float) -> void:
	var amp := 0.30 * _motion
	leg_front.rotation.z = swing * amp * dir
	leg_back.rotation.z = -swing * amp * dir
	leg_front.position = Vector3(_px(LEG_SPREAD), _joint(ROW_HIP), 0.0)
	leg_back.position = Vector3(_px(-LEG_SPREAD), _joint(ROW_HIP), 0.0)
	if arm_front.visible:
		var arm_amp := 0.22 * _motion
		arm_front.rotation.z = swing * arm_amp * dir
		arm_back.rotation.z = -swing * arm_amp * dir
		arm_front.position.y = _joint(ROW_SHOULDER) + bob
		arm_back.position.y = _joint(ROW_SHOULDER) + bob


## 攻击姿势。正面视角下"抬手施法"，侧视视角下"抡臂挥杖"。
func _play_attack_pose(k: float, dir: float, bob: float) -> void:
	if ANIM_STYLE == AnimStyle.FRONT:
		var arc := sin(clampf(k, 0.0, 1.0) * PI)
		for part in [torso, head, hat]:
			if part.visible:
				part.rotation.z = -0.06 * arc * dir
		if arm_front.visible:
			arm_front.position.y = _joint(ROW_SHOULDER) + bob + 0.17 * arc
			arm_front.rotation.z = 0.0
	else:
		var lean := lerpf(-0.18, 0.20, k) * dir
		for part in [torso, head, hat]:
			if part.visible:
				part.rotation.z = lean
		if arm_front.visible:
			arm_front.rotation.z = lerpf(-1.1, 0.7, k) * dir
