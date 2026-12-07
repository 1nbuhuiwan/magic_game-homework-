extends Area3D
## 护法祭坛：森林沿途的三道关卡。
##
## 流程（用户 2026-12-05 定的）：
##   玩家进入范围 → 之前刷的怪往后退、退到视线外消失 → 屏障升起、护法现身 →
##   打倒护法 → 屏障消失、放行。三位都倒下，圣殿门才开。
##
## 这个脚本只管"这一座神殿"：触发、屏障、召唤护法、监听死亡。
## 退怪/暂停刷怪/开门由关卡（forest_level.gd）统一调度。

signal started(index: int)
signal cleared(index: int)

const GUARDIAN_SCENE := "res://scenes/enemies/guardian.tscn"
## 四位护法各自的场景（树木 / 高阶魔法 / 灵魂 / 不死）
const GUARDIAN_SCENES := {
	"tree": "res://scenes/enemies/guardian_tree.tscn",
	"archmage": "res://scenes/enemies/guardian_archmage.tscn",
	"soul": "res://scenes/enemies/guardian_soul.tscn",
	"undying": "res://scenes/enemies/guardian_undying.tscn",
}

@export var index: int = 0
## 护法种类：tree / archmage / soul / undying（空 = 通用石卫）
@export var guardian_kind: String = ""
@export var guardian_name: String = "石卫"
@export var element: int = 0
@export var max_health: float = 320.0
@export var trigger_radius: float = 13.0
## 屏障半宽（覆盖整条林带）；关卡按 band_half 传进来
@export var barrier_half: float = 44.0
## 屏障离神殿中心多远（挡在"往前"的方向）
@export var barrier_forward: float = 12.0

var done: bool = false
var guardian: Node3D = null
var started_once: bool = false

var _guardian_kind: String = ""
var _seal_ring: MeshInstance3D
var _barrier: StaticBody3D
var _barrier_visual: MeshInstance3D
var _pedestal: Node3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2          # 玩家身体在 layer 2（交互物件是 16，别搞混）
	# 先关监听：关卡 _ready 期间玩家可能还在默认位置，会误触
	monitoring = false
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = trigger_radius
	shape.shape = sphere
	add_child(shape)
	body_entered.connect(_on_body_entered)
	# 玩家摆好位置再开监听
	await get_tree().create_timer(0.6).timeout
	if is_inside_tree():
		monitoring = true
	_build_pedestal()
	_build_barrier()
	EventBus.enemy_died.connect(_on_enemy_died)


func _process(_delta: float) -> void:
	# 不死护法：玩家和他同时在结界圈里 1.5 秒 → 闭门
	if _guardian_kind != "undying" or guardian == null or not is_instance_valid(guardian):
		return
	if not guardian.has_method("try_seal"):
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if guardian.try_seal(player):
		set_process(false)


## 结界圈：地上一个金色圆环（平铺）。
func _build_seal_ring(center: Vector3, radius: float) -> void:
	_seal_ring = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(radius * 2.4, radius * 2.4)
	_seal_ring.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = load("res://assets/sprites/fx/guardian/rune_circle_00.png")
	mat.albedo_color = Color(1.0, 0.92, 0.6, 0.75)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_seal_ring.material_override = mat
	_seal_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_seal_ring)
	_seal_ring.global_position = Vector3(center.x, 0.06, center.z)
	_seal_ring.rotation.x = -PI * 0.5


## 玩家踩进范围：升屏障、叫护法。
func _on_body_entered(body: Node3D) -> void:
	if started_once or done:
		return
	if body == null or not body.is_in_group("player"):
		return
	# 距离校验：只认"真的站在祭坛附近"的玩家（首帧玩家还在默认位置时可能误触）
	if body.global_position.distance_to(global_position) > trigger_radius * 1.6:
		return
	started_once = true
	_set_barrier(true)
	_spawn_guardian()
	started.emit(index)
	EventBus.guardian_reached.emit(guardian_name)


func _spawn_guardian() -> void:
	var path: String = str(GUARDIAN_SCENES.get(guardian_kind, GUARDIAN_SCENE))
	var scene: PackedScene = load(path)
	if scene == null:
		return
	guardian = scene.instantiate() as Node3D
	guardian.set("element", element)
	guardian.set("display_name", guardian_name)
	guardian.set("max_health", max_health)
	guardian.position = position
	var host := get_parent()
	host.add_child(guardian)
	guardian.global_position = position + Vector3(0.0, 0.0, 0.0)
	# 不死护法：在场地一角摆一个"飞升者住所"的结界圈
	if guardian_kind == "undying" and guardian.has_method("set_seal"):
		var seal := position + Vector3(barrier_forward * 0.45, 0.0, 7.0)
		guardian.set_seal(seal, 3.0)
		_build_seal_ring(seal, 3.0)
	_guardian_kind = guardian_kind
	GuardianFx.shockwave(host, position, 3.2, Elements.tint(element))
	GuardianFx.dust(host, position)


## 护法倒下：屏障消失、放行。
func _on_enemy_died(enemy: Node3D, _at: Vector3) -> void:
	if done or enemy == null or enemy != guardian:
		return
	done = true
	guardian = null
	_set_barrier(false)
	_extinguish()
	cleared.emit(index)


func _set_barrier(active: bool) -> void:
	if _barrier != null:
		_barrier.set_deferred("collision_layer", 1 if active else 0)
		_barrier.set_deferred("collision_mask", 0)
	if _barrier_visual != null:
		_barrier_visual.visible = active
		var mat := _barrier_visual.material_override as StandardMaterial3D
		if mat != null:
			if active:
				mat.albedo_color.a = 0.0
				var tw := _barrier_visual.create_tween()
				tw.tween_property(mat, "albedo_color:a", 0.38, 0.35)
			else:
				mat.albedo_color.a = 0.0


## 屏障：一道贴地的符文墙，挡住"往前"的路。没触发时完全不挡人、不可见。
func _build_barrier() -> void:
	_barrier = StaticBody3D.new()
	_barrier.name = "GuardianBarrier"
	_barrier.collision_layer = 0
	_barrier.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 8.0, barrier_half * 2.0)
	shape.shape = box
	_barrier.add_child(shape)
	_barrier.position = Vector3(barrier_forward, 4.0, 0.0)
	add_child(_barrier)

	_barrier_visual = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(barrier_half * 2.0, 7.0)
	_barrier_visual.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = load("res://assets/sprites/fx/guardian/rune_circle_00.png")
	mat.albedo_color = Color(0.95, 0.82, 0.5, 0.38)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_scale = Vector3(barrier_half * 2.0 / 7.0, 1.1, 1.0)
	_barrier_visual.material_override = mat
	_barrier_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_barrier_visual.position = Vector3(barrier_forward, 3.6, 0.0)
	_barrier_visual.rotation.y = PI * 0.5
	_barrier_visual.visible = false
	add_child(_barrier_visual)


## 神殿本体：一座石基座 + 头顶悬浮的符文环（护法出场的"座位"）。
func _build_pedestal() -> void:
	_pedestal = Node3D.new()
	_pedestal.name = "Pedestal"
	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.45
	cyl.bottom_radius = 1.0
	cyl.height = 1.1
	cyl.radial_segments = 6
	base.mesh = cyl
	base.position.y = 0.55
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.30, 0.32, 0.38)
	stone.roughness = 0.9
	base.material_override = stone
	_pedestal.add_child(base)
	var rune := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(3.4, 3.4)
	rune.mesh = quad
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_texture = load("res://assets/sprites/fx/guardian/rune_circle_00.png")
	rm.albedo_color = Color(0.95, 0.82, 0.5, 0.75)
	rm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	rune.material_override = rm
	rune.position.y = 0.05
	rune.rotation.x = -PI * 0.5
	_pedestal.add_child(rune)
	# 基座放在路侧（护法本体在路中间出场，两者不能重叠，否则挡视线）
	_pedestal.position = Vector3(0.0, 0.0, -9.0)
	var label := Label3D.new()
	label.text = guardian_name
	label.font_size = 40
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position.y = 2.6
	_pedestal.add_child(label)
	add_child(_pedestal)


## 打倒之后把基座上的符文环熄掉，表示"这里完事了"。
func _extinguish() -> void:
	if _pedestal == null:
		return
	for c in _pedestal.get_children():
		if c is Label3D:
			(c as Label3D).text = "%s（已安息）" % guardian_name
