class_name CharacterRig
extends Node3D
## 剪影分件角色（paper-doll）。
##
## 整个 Rig 是一块**朝向相机的平面**，各个部件（腿 / 躯干 / 手 / 头 / 帽子）
## 是这块平面里的 Sprite3D，靠局部旋转和位移做动作。
##
## 两个关键约定：
##
## 1. 部件**不能开 billboard**。billboard 会把节点自身的旋转整个覆盖掉，
##    开了就转不动了。朝向由整个 Rig 统一负责（跟着相机走）。
## 2. 画序靠 `render_priority`，不靠深度 —— 所有部件都在同一个平面上，
##    深度分不出先后。
##
## 关节高度和 tools/gen_art.py 里的分件布局必须一致，改一边要改两边。

## 部件之间的前后错位（世界单位）。远小于一个像素的视觉偏移，
## 但足够让深度排序分得清先后。
##
## 不用 render_priority 是因为那会和场景里其他透明物体（树、阴影）
## 抢同一个优先级区间，导致一棵树被插进角色身体中间。
const DEPTH_STEP := 0.02
## 挥杖动作的时长（秒）。
const ATTACK_TIME := 0.30

## 一张贴图像素对应多少世界单位。全身 142 像素 → 约 1.56 世界单位。
const PIXEL_SIZE := 0.00726

## 关节行号，单位是**分件画布的像素行**（从画布顶往下数）。
## 分件画布和菜单立绘用的是同一套坐标：64x88，脚底在第 86 行、角色中心在第 32 列。
## 摆位置时要换算成"离脚底多高"，见 _joint()。
##
## 贴图尺寸 = 美术像素 × 4（像素版）。换回矢量版时这几个数要跟着改，
## 对应关系在 tools/gen_art*.py 里有注释。
const HIP := 185.0
const TORSO_BOTTOM := 200.0
const SHOULDER := 115.0
const NECK := 100.0
const HAT_BASE := 55.0
const FOOT_ROW := 215.0
const CENTER_COL := 80.0

## 两条腿之间、两条手臂之间的横向间距（像素）。
const LEG_SPREAD := 20.0
const ARM_SPREAD := 32.5
## 手臂静止时向外张开的弧度。不加这个，手会被袍子下摆吃掉。
const ARM_REST_TILT := 0.10

const PALETTE_DIR := "res://assets/sprites/char"
const FALLBACK_PALETTE := "arcane"

@onready var leg_back: Sprite3D = $LegBack
@onready var leg_front: Sprite3D = $LegFront
@onready var arm_back: Sprite3D = $ArmBack
@onready var arm_front: Sprite3D = $ArmFront
@onready var torso: Sprite3D = $Torso
@onready var head: Sprite3D = $Head
@onready var hat: Sprite3D = $Hat
@onready var hand: Node3D = $ArmFront/Hand
@onready var weapon: Sprite3D = $ArmFront/Hand/Weapon

var _parts: Array[Sprite3D] = []
var _palette: String = ""
var _basis: Basis = Basis()
var _flip: bool = false
var _phase: float = 0.0
var _motion: float = 0.0
var _attack: float = 0.0


func _ready() -> void:
	_parts = [leg_back, arm_back, torso, leg_front, head, hat, arm_front, weapon]
	_place_parts()
	set_palette(FALLBACK_PALETTE)
	_follow_camera()


func _process(delta: float) -> void:
	_follow_camera()
	_animate(delta)


## 换一整套贴图。名字对应 assets/sprites/char/ 下的文件夹。
func set_palette(palette: String) -> void:
	if palette == _palette:
		return
	var dir := "%s/%s" % [PALETTE_DIR, palette]
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir)):
		dir = "%s/%s" % [PALETTE_DIR, FALLBACK_PALETTE]
		palette = FALLBACK_PALETTE
	_palette = palette
	head.texture = load("%s/head.png" % dir)
	torso.texture = load("%s/torso.png" % dir)
	arm_back.texture = load("%s/arm.png" % dir)
	arm_front.texture = load("%s/arm.png" % dir)
	leg_back.texture = load("%s/leg.png" % dir)
	leg_front.texture = load("%s/leg.png" % dir)
	hat.texture = load("%s/hat.png" % dir)
	weapon.texture = load("%s/staff.png" % dir)


## 0 = 站住，1 = 全速跑。用来控制摆动的幅度和频率。
func set_motion(amount: float, face_left: bool) -> void:
	_motion = clampf(amount, 0.0, 1.4)
	if face_left != _flip:
		_flip = face_left
		_place_parts()


## 上色。整个角色统一染，不做逐部件区分。
func set_tint(color: Color) -> void:
	for part in _parts:
		part.modulate = color


func facing_left() -> bool:
	return _flip


## 所有部件都是同一个平面，跟着相机一起转，才能永远正对镜头。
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


## 把部件摆到各自的关节上。
##
## 腿和手是"从关节往下长"，所以贴图顶端对在关节上（offset.y 取负）；
## 躯干、头、帽子是"从关节往上长"，贴图底端对在关节上（offset.y 取正）。
func _place_parts() -> void:
	var dir := -1.0 if _flip else 1.0
	# 第三个分量是画序：数值越大离相机越远，越早画。
	# 顺序是 后腿 → 前腿 → 后手 → 躯干 → 头 → 帽子 → 前手。
	leg_back.position = Vector3(_px(-LEG_SPREAD), _joint(HIP), DEPTH_STEP * 6.0)
	leg_front.position = Vector3(_px(LEG_SPREAD), _joint(HIP), DEPTH_STEP * 5.0)
	arm_back.position = Vector3(_px(ARM_SPREAD), _joint(SHOULDER), DEPTH_STEP * 4.0)
	torso.position = Vector3(0.0, _joint(TORSO_BOTTOM), DEPTH_STEP * 3.0)
	head.position = Vector3(0.0, _joint(NECK), DEPTH_STEP * 2.0)
	hat.position = Vector3(0.0, _joint(HAT_BASE), DEPTH_STEP)
	arm_front.position = Vector3(_px(-ARM_SPREAD), _joint(SHOULDER), 0.0)

	# offset 的单位是贴图像素，取半个高度就能把底/顶对齐到节点原点。
	# offset = 关节行 - 半个画布高（画布 88 高，所以是 -44）
	leg_back.offset = Vector2(0.0, -21.5)
	leg_front.offset = Vector2(0.0, -21.5)
	arm_back.offset = Vector2(0.0, -38.5)
	arm_front.offset = Vector2(0.0, -38.5)
	torso.offset = Vector2(0.0, 90.0)
	head.offset = Vector2(0.0, -10.0)
	hat.offset = Vector2(0.0, -55.0)
	weapon.offset = Vector2(0.0, 43.5)

	# 镜像不靠负缩放（会翻掉面朝向），改成镜像站位 + 翻转贴图。
	leg_back.position.x *= dir
	leg_front.position.x *= dir
	hand.position = Vector3(0.0, -61.7 * PIXEL_SIZE, 0.0)
	arm_back.position.x *= dir
	arm_front.position.x *= dir
	for part in _parts:
		part.flip_h = _flip
		part.pixel_size = PIXEL_SIZE
		# 像素风的贴图必须用最近邻采样，否则放大后会糊成一团。
		part.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST


## 施法时抡一下法杖。武器挂在手上，所以挥手臂就等于挥武器 ——
## 以后换成别的武器，动作是一样的。
func play_attack() -> void:
	_attack = ATTACK_TIME


func _animate(delta: float) -> void:
	# 站住的时候还在缓慢呼吸，别像块木板。
	var rate := lerpf(1.6, 9.5, _motion)
	_phase += delta * rate

	var swing := sin(_phase)
	var amplitude := 0.26 * _motion
	var dir := -1.0 if _flip else 1.0
	leg_back.rotation.z = swing * amplitude * dir
	leg_front.rotation.z = -swing * amplitude * dir
	arm_back.rotation.z = (-ARM_REST_TILT - swing * amplitude * 0.7) * dir
	if _attack > 0.0:
		# 抬手 → 下劈，走一段弧
		_attack = maxf(0.0, _attack - delta)
		var k := 1.0 - _attack / ATTACK_TIME
		arm_front.rotation.z = (ARM_REST_TILT + lerpf(1.15, -0.75, k)) * dir
	else:
		arm_front.rotation.z = (ARM_REST_TILT + swing * amplitude * 0.7) * dir

	# 走动时上下颠一点，站住时轻微呼吸。
	var bob := absf(sin(_phase)) * 0.028 * _motion + sin(_phase) * 0.006
	torso.position.y = _joint(TORSO_BOTTOM) + bob
	head.position.y = _joint(NECK) + bob
	hat.position.y = _joint(HAT_BASE) + bob


## 画布行号 → 离脚底的世界高度。行号越小越靠上，所以是减。
func _joint(row: float) -> float:
	return (FOOT_ROW - row) * PIXEL_SIZE


func _px(value: float) -> float:
	return value * PIXEL_SIZE
