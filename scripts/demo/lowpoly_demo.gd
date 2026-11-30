extends Node3D
## 3D 低模对比 Demo。
##
## 固定 45° 相机 + 低模角色 + toon 材质 + 反向外扩描边。
## 素材全部来自 Poly Pizza 上的 Quaternius 包：
##   Animated Wizard  CC-BY 3.0
##   Goblin / Skeleton / Slime  CC0
##
## 运行：Godot --path . res://scenes/demo/lowpoly_demo.tscn
## 操作：WASD 移动，Space 施法，R 重开。

const MODEL_DIR := "res://assets/models/demo"
const WIZARD_HEIGHT := 1.65
const GOBLIN_HEIGHT := 1.05
const SKELETON_HEIGHT := 1.75
const SLIME_HEIGHT := 0.9
## Quaternius 的模型正面朝 -Z；如果截图发现是背面，把它改成 0。
const FORWARD_OFFSET := 0.0

var _wizard: Node3D
var _wizard_ap: AnimationPlayer
var _wizard_idle := ""
var _wizard_walk := ""
var _wizard_attack := ""
var _slime: Node3D
var _slime_ap: AnimationPlayer
var _slime_idle := ""

var _outline_mat: ShaderMaterial
var _cast_cd := 1.2
var _attacking := 0.0
var _moving := false
## 法师的模型正面朝 -Z；骷髅/哥布林 +Z；史莱姆 +X。
var _wizard_yaw_offset := PI * 0.5
var _fireflies: Array[MeshInstance3D] = []
var _firefly_base: Array[Vector3] = []


func _ready() -> void:
	_outline_mat = _make_outline_material()
	_build_environment()
	_build_ground()
	_build_props()
	_build_camera()
	_spawn_models()
	_build_fireflies()
	_build_ui()


# ---------------------------------------------------------------- 场景

func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.09, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.54, 0.68)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.20, 0.26)
	env.fog_density = 0.012
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.1
	env.glow_hdr_threshold = 0.8

	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.03, 0.05, 0.10)
	sky_mat.sky_horizon_color = Color(0.17, 0.25, 0.32)
	sky_mat.ground_bottom_color = Color(0.05, 0.08, 0.06)
	sky_mat.ground_horizon_color = Color(0.10, 0.16, 0.12)
	sky_mat.sun_angle_max = 12.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 35.0
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25.0, 145.0, 0.0)
	fill.light_color = Color(0.50, 0.65, 1.0)
	fill.light_energy = 0.35
	add_child(fill)

	var rim := OmniLight3D.new()
	rim.position = Vector3(0.0, 2.8, -3.0)
	rim.light_color = Color(0.45, 0.65, 1.0)
	rim.light_energy = 2.0
	rim.omni_range = 9.0
	add_child(rim)


func _build_ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40.0, 40.0)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.36, 0.20)
	mat.roughness = 1.0
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	ground.material_override = mat
	add_child(ground)

	var patches := [
		[Vector3(-2.6, 0.006, 2.6), 1.0, Color(0.23, 0.35, 0.19)],
		[Vector3(2.8, 0.006, 2.2), 0.9, Color(0.23, 0.35, 0.19)],
		[Vector3(-0.5, 0.006, -2.8), 1.2, Color(0.22, 0.34, 0.18)],
		[Vector3(4.0, 0.006, -2.0), 0.7, Color(0.24, 0.36, 0.20)],
		[Vector3(-4.2, 0.006, -1.0), 0.8, Color(0.23, 0.35, 0.19)]
	]
	for p in patches:
		var patch := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = p[1]
		pm.bottom_radius = p[1]
		pm.height = 0.01
		pm.radial_segments = 10
		patch.mesh = pm
		patch.position = p[0]
		patch.material_override = _toon_mat(p[2])
		add_child(patch)

	for i in 18:
		var tuft := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.0
		tm.bottom_radius = 0.06
		tm.height = 0.28
		tm.radial_segments = 4
		tuft.mesh = tm
		var a := float(i) * 2.399
		var r := 2.0 + float(i % 5) * 0.9
		tuft.position = Vector3(cos(a) * r, 0.14, sin(a) * r)
		tuft.material_override = _toon_mat(Color(0.22, 0.38, 0.18))
		add_child(tuft)


func _build_props() -> void:
	_add_tree(Vector3(-5.2, 0.0, -3.2), 1.0)
	_add_tree(Vector3(5.4, 0.0, -3.6), 0.9)
	_add_tree(Vector3(-6.2, 0.0, 2.0), 1.1)
	_add_tree(Vector3(6.0, 0.0, 1.6), 1.0)
	_add_tree(Vector3(-2.2, 0.0, -5.6), 0.8)
	_add_rock(Vector3(-4.0, 0.0, 4.0), Vector3(1.0, 0.6, 0.8))
	_add_rock(Vector3(4.2, 0.0, 4.2), Vector3(0.8, 0.5, 1.0))
	_add_rock(Vector3(0.5, 0.0, 5.2), Vector3(0.6, 0.4, 0.6))


func _add_tree(pos: Vector3, s: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * s
	add_child(root)

	var trunk := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.12
	tm.bottom_radius = 0.20
	tm.height = 1.5
	tm.radial_segments = 6
	trunk.mesh = tm
	trunk.position.y = 0.75
	trunk.material_override = _toon_mat(Color(0.34, 0.21, 0.12))
	root.add_child(trunk)

	for i in 2:
		var foliage := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.bottom_radius = 0.95 - float(i) * 0.28
		cm.top_radius = 0.0
		cm.height = 1.7 - float(i) * 0.35
		cm.radial_segments = 7
		foliage.mesh = cm
		foliage.position.y = 1.75 + float(i) * 0.85
		foliage.material_override = _toon_mat(Color(0.18, 0.42 + float(i) * 0.04, 0.22))
		root.add_child(foliage)


func _add_rock(pos: Vector3, s: Vector3) -> void:
	var rock := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.7
	sm.height = 1.4
	sm.radial_segments = 6
	sm.rings = 3
	rock.mesh = sm
	rock.position = pos + Vector3(0.0, 0.35 * s.y, 0.0)
	rock.scale = s
	rock.material_override = _toon_mat(Color(0.38, 0.40, 0.44))
	add_child(rock)


func _build_camera() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(4.6, 4.6, 5.6)
	add_child(cam)
	cam.look_at(Vector3(0.0, 1.0, 0.0))
	cam.fov = 35.0
	cam.current = true


func _toon_mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	return mat


func _make_outline_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;
uniform float width = 0.022;
void vertex() {
	VERTEX += NORMAL * width;
}
void fragment() {
	ALBEDO = vec3(0.055, 0.045, 0.07);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("width", 0.022)
	return mat


# ---------------------------------------------------------------- 角色

func _spawn_models() -> void:
	var w := _spawn_model("%s/anim_wizard.glb" % MODEL_DIR, WIZARD_HEIGHT,
		Vector3(-1.5, 0.0, 0.4), "|idle", "|walk", "|spell1")
	_wizard = w["root"]
	_wizard_ap = w["ap"]
	_wizard_idle = w["idle"]
	_wizard_walk = w["walk"]
	_wizard_attack = w["attack"]

	var g := _spawn_model("%s/goblin.glb" % MODEL_DIR, GOBLIN_HEIGHT,
		Vector3(2.7, 0.0, -0.8), "|idle", "|walk", "|attack")
	_face_camera(g["root"], 0.0)

	var sk := _spawn_model("%s/skeleton.glb" % MODEL_DIR, SKELETON_HEIGHT,
		Vector3(-2.7, 0.0, -0.9), "skeleton_idle", "skeleton_running", "skeleton_attack")
	_face_camera(sk["root"], 0.0)

	var sl := _spawn_model("%s/slime.glb" % MODEL_DIR, SLIME_HEIGHT,
		Vector3(1.5, 0.0, 0.7), "slime_idle", "slime_walk", "slime_attack")
	_slime = sl["root"]
	_slime_ap = sl["ap"]
	_slime_idle = sl["idle"]
	_face_camera(_slime, -PI * 0.5)

	_face_camera(_wizard, _wizard_yaw_offset)


func _spawn_model(path: String, height: float, pos: Vector3,
		idle_key: String, walk_key: String, attack_key: String) -> Dictionary:
	var packed := load(path) as PackedScene
	if packed == null:
		push_error("模型加载失败：" + path)
		return {}
	var root := packed.instantiate() as Node3D
	add_child(root)

	var aabb := _model_aabb(root)
	var s := height / maxf(aabb.size.y, 0.001)
	root.scale = Vector3.ONE * s
	root.position = Vector3(pos.x, -aabb.position.y * s, pos.z)

	_apply_toon(root)
	# 蒙皮网格的反向外扩描边会炸，先关掉；后面用屏幕空间描边替代。
	# _add_outline(root)

	var ap: AnimationPlayer = null
	for c in root.find_children("*", "AnimationPlayer", true, false):
		ap = c as AnimationPlayer
		break
	var idle := _find_anim(ap, idle_key)
	var walk := _find_anim(ap, walk_key)
	var attack := _find_anim(ap, attack_key)
	if ap != null and idle != "":
		_play_loop(ap, idle)
		ap.animation_finished.connect(_on_anim_finished.bind(ap))
	return {"root": root, "ap": ap, "idle": idle, "walk": walk, "attack": attack}


func _model_aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for c in root.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var b := mi.get_aabb()
		var xf := root.global_transform.affine_inverse() * mi.global_transform
		b = xf * b
		if first:
			out = b
			first = false
		else:
			out = out.merge(b)
	return out


func _apply_toon(root: Node3D) -> void:
	for c in root.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i)
			if mat is BaseMaterial3D:
				var m := mat.duplicate() as BaseMaterial3D
				m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
				m.specular_mode = BaseMaterial3D.SPECULAR_TOON
				m.roughness = 1.0
				m.rim_enabled = true
				m.rim = 0.25
				m.rim_tint = 0.3
				mi.set_surface_override_material(i, m)


func _add_outline(root: Node3D) -> void:
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	for c in meshes:
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var o := MeshInstance3D.new()
		o.mesh = mi.mesh
		o.skin = mi.skin
		o.skeleton = mi.skeleton
		o.transform = mi.transform
		o.material_override = _outline_mat
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		o.extra_cull_margin = 0.15
		mi.get_parent().add_child(o)


func _face_camera(n: Node3D, yaw_offset: float) -> void:
	if n == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var d := cam.global_position - n.global_position
	n.rotation.y = atan2(d.x, d.z) + yaw_offset


# ---------------------------------------------------------------- 动画 / 施法

func _find_anim(ap: AnimationPlayer, key: String) -> String:
	if ap == null or key == "":
		return ""
	var loose := ""
	for a in ap.get_animation_list():
		var n := a.to_lower()
		if n.ends_with("|" + key) or n == key:
			return a
		if loose == "" and n.contains(key):
			loose = a
	return loose


func _play_loop(ap: AnimationPlayer, name: String) -> void:
	if ap == null or name == "":
		return
	if ap.current_animation == name and ap.is_playing():
		return
	var a := ap.get_animation(name)
	if a != null:
		a.loop_mode = Animation.LOOP_LINEAR
	ap.play(name, 0.2)


func _play_once(ap: AnimationPlayer, name: String) -> void:
	if ap == null or name == "":
		return
	var a := ap.get_animation(name)
	if a != null:
		a.loop_mode = Animation.LOOP_NONE
	ap.play(name, 0.08)


func _on_anim_finished(_anim: String, ap: AnimationPlayer) -> void:
	if ap == _wizard_ap:
		_attacking = 0.0
		_play_loop(_wizard_ap, _wizard_idle)


func _cast() -> void:
	if _wizard == null or _slime == null:
		return
	_attacking = 0.9
	_play_once(_wizard_ap, _wizard_attack)
	var to := _slime.global_position - _wizard.global_position
	to.y = 0.0
	if to.length_squared() < 0.01:
		to = Vector3.BACK
	to = to.normalized()
	_wizard.rotation.y = atan2(to.x, to.z) + _wizard_yaw_offset

	var origin := _wizard.global_position + Vector3(0.0, 1.15, 0.0) + to * 0.35
	var target := _slime.global_position + Vector3(0.0, 0.55, 0.0)
	_spawn_orb(origin, target)


func _spawn_orb(origin: Vector3, target: Vector3) -> void:
	var orb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.10
	sphere.height = 0.20
	sphere.radial_segments = 8
	sphere.rings = 4
	orb.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.55, 0.15)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.10)
	mat.emission_energy_multiplier = 3.0
	orb.material_override = mat
	add_child(orb)
	orb.global_position = origin

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.20)
	light.light_energy = 1.2
	light.omni_range = 1.6
	orb.add_child(light)

	var t := create_tween()
	t.tween_property(orb, "global_position", target, 0.45)
	t.finished.connect(func() -> void:
		orb.queue_free()
	)


func _process(delta: float) -> void:
	if _wizard == null:
		return

	var dir := Vector3.ZERO
	if Input.is_key_pressed(KEY_W):
		dir.z -= 1.0
	if Input.is_key_pressed(KEY_S):
		dir.z += 1.0
	if Input.is_key_pressed(KEY_A):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		dir.x += 1.0

	if dir.length_squared() > 0.01:
		dir = dir.normalized()
		_wizard.position += dir * 2.6 * delta
		_wizard.position.x = clampf(_wizard.position.x, -5.0, 5.0)
		_wizard.position.z = clampf(_wizard.position.z, -4.0, 4.0)
		var yaw := atan2(dir.x, dir.z) + _wizard_yaw_offset
		_wizard.rotation.y = lerp_angle(_wizard.rotation.y, yaw, 10.0 * delta)
		if _attacking <= 0.0:
			_play_loop(_wizard_ap, _wizard_walk)
		_moving = true
	else:
		if _moving and _attacking <= 0.0:
			_play_loop(_wizard_ap, _wizard_idle)
		_moving = false

	_attacking = maxf(0.0, _attacking - delta)
	var t := Time.get_ticks_msec() * 0.001
	for i in _fireflies.size():
		var base: Vector3 = _firefly_base[i]
		_fireflies[i].position = base + Vector3(0.0, sin(t * 1.3 + float(i)) * 0.18, 0.0)
	_cast_cd -= delta
	if _cast_cd <= 0.0:
		_cast()
		_cast_cd = 2.8


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			get_tree().reload_current_scene()
		elif event.keycode == KEY_SPACE:
			_cast()


# ---------------------------------------------------------------- UI

func _build_fireflies() -> void:
	for i in 12:
		var f := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.035
		sm.height = 0.07
		sm.radial_segments = 6
		sm.rings = 3
		f.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.85, 0.4)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.8, 0.3)
		mat.emission_energy_multiplier = 4.0
		f.material_override = mat
		var a := float(i) * 2.399
		var r := 2.0 + float(i % 4) * 1.1
		var p := Vector3(cos(a) * r, 0.8 + float(i % 3) * 0.35, sin(a) * r)
		f.position = p
		add_child(f)
		_fireflies.append(f)
		_firefly_base.append(p)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var vignette := ColorRect.new()
	vignette.position = Vector2.ZERO
	vignette.size = Vector2(1600.0, 900.0)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vs := Shader.new()
	vs.code = """shader_type canvas_item;
void fragment() {
	vec2 uv = UV;
	float d = distance(uv, vec2(0.5));
	float a = smoothstep(0.42, 0.95, d) * 0.45;
	COLOR = vec4(0.0, 0.0, 0.03, a);
}
"""
	var vm := ShaderMaterial.new()
	vm.shader = vs
	vignette.material = vm
	layer.add_child(vignette)

	var title := Label.new()
	title.text = "3D LOW-POLY DEMO"
	title.position = Vector2(28.0, 20.0)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	layer.add_child(title)

	var hint := Label.new()
	hint.text = "WASD move    ·    Space cast    ·    R reset"
	hint.position = Vector2(28.0, 52.0)
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.72, 0.80, 0.90))
	layer.add_child(hint)

	var credit := Label.new()
	credit.text = "Animated Wizard — Quaternius (CC-BY 3.0)    ·    Goblin / Skeleton / Slime — Quaternius (CC0)    ·    Poly Pizza"
	credit.position = Vector2(28.0, 858.0)
	credit.add_theme_font_size_override("font_size", 13)
	credit.add_theme_color_override("font_color", Color(0.62, 0.70, 0.80))
	layer.add_child(credit)
