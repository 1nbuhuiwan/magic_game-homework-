extends RefCounted
## 怪物实际受伤时的短促像素粒子反馈（统一由 EnemyBase.take_damage 触发）。
##
## 近战：沿迎击方向飞溅亮金火星 + 胸口高度短斩痕；
## 远程/通用：带元素色的爆开碎粒；
## 机器人（monster_id 带 robot）：额外迸金属火星与灰色碎屑。
## 全部是 CPUParticles3D 方块粒子，短寿命、组内数量封顶、到点自动释放。

const GROUP := "hit_particles"
const STYLE_GENERIC := 0
const STYLE_MELEE := 1
const STYLE_RANGED := 2
const MAX_ALIVE := 40
const ROOT_LIFE := 0.38
const SLASH_LIFE := 0.14
## 命中点向来袭一侧偏移，并沿镜头朝向推到怪物广告牌前，避免斩痕被挡住。
const ANCHOR_SIDE_OFFSET := 0.24
const ANCHOR_CAMERA_PUSH := 0.30

static var _shared_material: StandardMaterial3D = null
static var _shared_mesh: QuadMesh = null


## 元素 → 碎粒主色。无属性（含普通弹）也要有清楚的暖白碎粒。
static func element_color(kind: int) -> Color:
	match kind:
		Elements.Kind.FIRE:
			return Color(1.0, 0.58, 0.22)
		Elements.Kind.WIND:
			return Color(0.48, 0.95, 0.78)
		Elements.Kind.ICE:
			return Color(0.62, 0.88, 1.0)
		Elements.Kind.WATER:
			return Color(0.34, 0.62, 1.0)
		Elements.Kind.DARK:
			return Color(0.68, 0.38, 0.96)
		Elements.Kind.ARCANE:
			return Color(0.78, 0.62, 1.0)
		_:
			return Color(0.98, 0.94, 0.80)


static func color_for(kind: int, fallback: Variant = null) -> Color:
	if kind >= 0:
		return element_color(kind)
	if fallback != null and fallback is Color:
		var c: Color = fallback
		if c.a > 0.01:
			return c
	return Color(0.96, 0.90, 0.76)


## 命中锚点：从敌人胸口位置向来袭一侧挪一点，再按镜头朝向推到广告牌前。
## EnemyBase 的 HitFx 与 hit_particles 共用这个点。
static func anchor_for(parent: Node, base_pos: Vector3, from_direction: Vector3) -> Vector3:
	var pos := base_pos
	var flat := Vector3(from_direction.x, 0.0, from_direction.z)
	if flat.length_squared() > 0.0001:
		pos -= flat.normalized() * ANCHOR_SIDE_OFFSET
	if parent != null and parent.is_inside_tree():
		var vp := parent.get_viewport()
		var cam := vp.get_camera_3d() if vp != null else null
		if cam != null:
			pos += cam.global_transform.basis.z.normalized() * ANCHOR_CAMERA_PUSH
	return pos


## 在 pos（已经是胸口高度）生成一次命中反馈。
## from_direction 是攻击者→怪物的方向；style 用本脚本 STYLE_* 常量；
## size_scale 由怪物碰撞体高度换算；metal 为机器人金属反馈。
## anchor_ready=true 表示调用方已经用 anchor_for 算过同一锚点，不再重复偏移。
static func spawn(parent: Node, pos: Vector3, from_direction: Vector3, color: Color,
		style: int, metal: bool, size_scale: float, element_kind: int,
		anchor_ready: bool = false) -> Node3D:
	if parent == null or not parent.is_inside_tree():
		return null
	if not _has_capacity(parent.get_tree()):
		return null
	if not anchor_ready:
		pos = anchor_for(parent, pos, from_direction)
	var root := Node3D.new()
	root.name = "HitBurst"
	root.add_to_group(GROUP)
	root.set_meta("style", style)
	root.set_meta("color", color)
	root.set_meta("metal", metal)
	root.set_meta("element", element_kind)
	parent.add_child(root)
	root.global_position = Vector3(pos.x, maxf(pos.y, 0.35), pos.z)

	var s := clampf(size_scale, 0.45, 1.45)
	var flat := Vector3(from_direction.x, 0.0, from_direction.z)
	var dir := Vector3(0.3, 0.55, 0.3)
	var back_dir := Vector3(-0.3, 0.55, -0.3)
	if flat.length_squared() > 0.0001:
		flat = flat.normalized()
		dir = (flat + Vector3.UP * 0.28).normalized()
		back_dir = (-flat + Vector3.UP * 0.42).normalized()
	else:
		dir = dir.normalized()
		back_dir = back_dir.normalized()

	if style == STYLE_MELEE:
		# 方向性亮金火星：主群顺着攻击方向溅出去，少量反溅回攻击者一侧。
		_add_particles(root, {
			"amount": 14, "lifetime": 0.28, "color": Color(1.0, 0.82, 0.28),
			"dir": dir, "spread": 36.0, "radius": 0.08 * s,
			"size": 0.095 * s, "v_min": 3.2 * s, "v_max": 7.5 * s,
			"gravity": Vector3(0.0, -9.5, 0.0), "damping": 2.0, "explosiveness": 0.97,
		})
		_add_particles(root, {
			"amount": 6, "lifetime": 0.20, "color": Color(1.0, 0.97, 0.72),
			"dir": dir, "spread": 20.0, "radius": 0.06 * s,
			"size": 0.06 * s, "v_min": 5.0 * s, "v_max": 10.0 * s,
			"gravity": Vector3(0.0, -8.0, 0.0), "damping": 3.0, "explosiveness": 0.98,
		})
		_add_particles(root, {
			"amount": 5, "lifetime": 0.22, "color": Color(1.0, 0.88, 0.52),
			"dir": back_dir, "spread": 52.0, "radius": 0.06 * s,
			"size": 0.062 * s, "v_min": 1.2 * s, "v_max": 3.2 * s,
			"gravity": Vector3(0.0, -7.5, 0.0), "damping": 2.0, "explosiveness": 0.95,
		})
		_add_slash(root, root.global_position, from_direction, s)
	else:
		# 远程/通用：向四周爆开带元素色的像素碎粒，外加更亮的细碎亮点。
		_add_particles(root, {
			"amount": 14, "lifetime": 0.30, "color": color,
			"dir": Vector3.UP, "spread": 180.0, "radius": 0.09 * s,
			"size": 0.105 * s, "v_min": 2.2 * s, "v_max": 5.8 * s,
			"gravity": Vector3(0.0, -8.5, 0.0), "damping": 1.5, "explosiveness": 0.96,
		})
		_add_particles(root, {
			"amount": 5, "lifetime": 0.22, "color": _brighten(color, 0.45),
			"dir": Vector3.UP, "spread": 180.0, "radius": 0.05 * s,
			"size": 0.065 * s, "v_min": 4.0 * s, "v_max": 8.0 * s,
			"gravity": Vector3(0.0, -7.0, 0.0), "damping": 2.0, "explosiveness": 0.98,
		})

	if metal:
		# 机器人：金属火花更硬更亮，碎屑更沉、块更大。
		_add_particles(root, {
			"amount": 7, "lifetime": 0.24, "color": Color(1.0, 0.95, 0.72),
			"dir": Vector3.UP, "spread": 180.0, "radius": 0.06 * s,
			"size": 0.06 * s, "v_min": 4.5 * s, "v_max": 10.0 * s,
			"gravity": Vector3(0.0, -13.0, 0.0), "damping": 1.5, "explosiveness": 0.98,
		})
		_add_particles(root, {
			"amount": 4, "lifetime": 0.34, "color": Color(0.56, 0.60, 0.65),
			"dir": Vector3.UP, "spread": 180.0, "radius": 0.08 * s,
			"size": 0.125 * s, "v_min": 1.6 * s, "v_max": 4.2 * s,
			"gravity": Vector3(0.0, -10.0, 0.0), "damping": 1.0, "explosiveness": 0.88,
		})

	var tw := root.create_tween()
	tw.tween_interval(ROOT_LIFE)
	tw.tween_callback(root.queue_free)
	return root


## 满 40 组就直接跳过本次分配，不再反复 new 出来再 queue_free。
static func _has_capacity(tree: SceneTree) -> bool:
	if tree == null:
		return true
	var alive := 0
	for node in tree.get_nodes_in_group(GROUP):
		if not node.is_queued_for_deletion():
			alive += 1
	return alive < MAX_ALIVE


static func _brighten(color: Color, amount: float) -> Color:
	return Color(
		minf(1.0, color.r + amount),
		minf(1.0, color.g + amount),
		minf(1.0, color.b + amount),
		1.0)


static func _particle_material() -> StandardMaterial3D:
	if _shared_material == null:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		mat.vertex_color_use_as_albedo = true
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.albedo_color = Color.WHITE
		_shared_material = mat
	return _shared_material


static func _particle_mesh() -> QuadMesh:
	if _shared_mesh == null:
		var mesh := QuadMesh.new()
		mesh.size = Vector2(1.0, 1.0)
		mesh.material = _particle_material()
		_shared_mesh = mesh
	return _shared_mesh


static func _add_particles(root: Node3D, cfg: Dictionary) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = int(cfg.get("amount", 10))
	p.lifetime = float(cfg.get("lifetime", 0.28))
	p.one_shot = true
	p.explosiveness = float(cfg.get("explosiveness", 0.95))
	p.randomness = float(cfg.get("randomness", 0.35))
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = float(cfg.get("radius", 0.07))
	p.direction = cfg.get("dir", Vector3.UP)
	p.spread = float(cfg.get("spread", 180.0))
	p.gravity = cfg.get("gravity", Vector3(0.0, -8.0, 0.0))
	var v_min: float = float(cfg.get("v_min", 2.5))
	var v_max: float = float(cfg.get("v_max", 6.0))
	p.initial_velocity_min = v_min
	p.initial_velocity_max = v_max
	var damping: float = float(cfg.get("damping", 1.5))
	p.damping_min = damping
	p.damping_max = damping * 1.4
	p.angular_velocity_min = -180.0
	p.angular_velocity_max = 180.0
	p.angle_min = 0.0
	p.angle_max = 360.0
	var px: float = float(cfg.get("size", 0.09))
	p.scale_amount_min = 0.65 * px
	p.scale_amount_max = 1.35 * px
	var base: Color = cfg.get("color", Color.WHITE)
	var grad := Gradient.new()
	grad.set_color(0, _brighten(base, 0.25))
	grad.set_color(1, Color(base.r * 0.45, base.g * 0.45, base.b * 0.45, 0.0))
	grad.add_point(0.55, Color(base.r, base.g, base.b, 0.95))
	p.color_ramp = grad
	p.mesh = _particle_mesh()
	root.add_child(p)
	p.emitting = true
	return p


static func _add_slash(root: Node3D, pos: Vector3, incoming: Vector3, scale: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.05 * scale, maxf(0.06, 0.075 * scale))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = Color(1.0, 0.94, 0.68, 0.95)
	quad.material = mat
	var slash := MeshInstance3D.new()
	slash.name = "Slash"
	slash.mesh = quad
	slash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(slash)
	var cam := root.get_viewport().get_camera_3d() if root.is_inside_tree() else null
	var basis := Basis.IDENTITY
	if cam != null:
		var cb := cam.global_transform.basis
		var projected := Vector3(incoming.dot(cb.x), incoming.dot(cb.y), 0.0)
		var angle := deg_to_rad(35.0)
		if projected.length_squared() > 0.001:
			# 斩痕横切迎击方向。
			angle = atan2(projected.y, projected.x) + deg_to_rad(62.0)
		basis = cb.rotated(cb.z, angle)
	else:
		basis = Basis(Vector3.UP, 0.0)
	slash.global_transform = Transform3D(basis, pos)
	var tw := slash.create_tween()
	tw.set_parallel(true)
	tw.tween_property(slash, "scale", Vector3(1.25, 0.5, 1.0), SLASH_LIFE)
	tw.tween_property(mat, "albedo_color", Color(1.0, 0.94, 0.68, 0.0), SLASH_LIFE)
