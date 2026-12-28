class_name GuardianFx
extends RefCounted
## 护法的攻击特效（全部是运行时拼的节点，用完自毁）。
##
## 设计分镜见 docs/护法美术标准.md §5：冲击波环 / 符文法阵 / 锥形光束 / 石屑 / 尘土 / 碎石堆。
## 之所以不摆 3D 薄板、也不用带网格的场景：这些特效都贴地（y ≤ 0.1），
## 和"走人的平面 y ≤ 0.01"的约定一致，不会挡脚。

const FX_DIR := "res://assets/sprites/fx/guardian/"


## 变体目录：护法交付了 frost / wind 两套特效（缺的图回落到根目录那套）。
static func _dir(variant: String) -> String:
	return FX_DIR + (variant + "/" if variant != "" else "")


static func _frames(prefix: String, count: int, variant: String = "") -> Array:
	var out: Array = []
	for i in count:
		var p := "%s%s_%02d.png" % [_dir(variant), prefix, i]
		if not ResourceLoader.exists(p):
			p = "%s%s_%02d.png" % [FX_DIR, prefix, i]
		if ResourceLoader.exists(p):
			out.append(load(p))
	return out


## 单张特效图：先找变体目录，再回落根目录。
static func _tex(name: String, variant: String = "") -> Texture2D:
	var p := "%s%s.png" % [_dir(variant), name]
	if not ResourceLoader.exists(p):
		p = "%s%s.png" % [FX_DIR, name]
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


static func _sprite(tex: Texture2D, pixel: float = 0.02, flat: bool = false) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = pixel
	# flat = 平铺在地面（冲击波环 / 预警圈 / 碎石堆）；
	# 不 flat 的才面向镜头（尘土）。
	s.billboard = BaseMaterial3D.BILLBOARD_DISABLED if flat else BaseMaterial3D.BILLBOARD_ENABLED
	if flat:
		s.rotation.x = -PI * 0.5
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.cast_shadow = 0
	s.no_depth_test = false
	return s


## 砸地冲击波：从脚下向外扩的环，12 帧内消失。
## radius 是"最终外径"（米）；帧里环画到 82/160 的宽度，按它换算 pixel_size。
static func shockwave(parent: Node, pos: Vector3, radius: float, tint: Color,
		variant: String = "") -> void:
	if parent == null:
		return
	var frames := _frames("shockwave", 6, variant)
	if frames.is_empty():
		return
	var s := AnimatedSprite3D.new()
	var af := SpriteFrames.new()
	if not af.has_animation("default"):
		af.add_animation("default")
	for f in frames:
		af.add_frame("default", f)
	af.set_animation_speed("default", 18.0)
	af.set_animation_loop("default", false)
	s.sprite_frames = af
	s.animation = "default"
	# 平铺在地上：这组帧画的是"地面环 + 碎块"，立起来只会看到半圈（2026-12-05 实装）
	s.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	s.rotation.x = -PI * 0.5
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.cast_shadow = 0
	s.pixel_size = radius / 82.0
	s.modulate = tint
	s.position = Vector3(pos.x, 0.06, pos.z)
	s.add_to_group("guardian_fx")
	parent.add_child(s)
	s.play("default")
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, 0.5).set_delay(0.18)
	tw.tween_callback(s.queue_free)


## 预警圈：砸地前 0.75 秒贴在地上，提示"这块要炸了"。
static func slam_warn(parent: Node, pos: Vector3, radius: float, variant: String = "") -> void:
	if parent == null:
		return
	var tex := _tex("slam_warn", variant)
	if tex == null:
		return
	var s := _sprite(tex, radius / 42.0, true)
	s.position = Vector3(pos.x, 0.05, pos.z)
	s.modulate = Color(1.0, 0.55, 0.45, 0.9)
	parent.add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.15, 0.6)
	tw.tween_callback(s.queue_free)


## 符文法阵：挂在护法头顶，蓄力期间一直转（duration 秒后自毁）。
static func rune_circle(parent: Node3D, duration: float, tint: Color,
		variant: String = "") -> Node3D:
	if parent == null:
		return null
	var frames := _frames("rune_circle", 4, variant)
	if frames.is_empty():
		return null
	var s := AnimatedSprite3D.new()
	var af := SpriteFrames.new()
	if not af.has_animation("default"):
		af.add_animation("default")
	for f in frames:
		af.add_frame("default", f)
	af.set_animation_speed("default", 10.0)
	s.sprite_frames = af
	s.animation = "default"
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.cast_shadow = 0
	s.pixel_size = 0.016
	s.modulate = tint
	s.position = Vector3(0, 2.9, 0)
	s.add_to_group("guardian_fx")
	parent.add_child(s)
	s.play("default")
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, 0.25).set_delay(maxf(0.1, duration - 0.25))
	tw.tween_callback(s.queue_free)
	return s


## 锥形光束：贴地的四边形，从 from 拉向 to（只用来表现，判定在护法脚本里）。
static func beam(parent: Node, from: Vector3, to: Vector3, tint: Color,
		variant: String = "") -> void:
	if parent == null:
		return
	var core := _tex("beam_core", variant)
	var edge := _tex("beam_edge", variant)
	if core == null or edge == null:
		return
	var dir := to - from
	dir.y = 0.0
	var length := dir.length()
	if length < 0.1:
		return
	var mid := (from + to) * 0.5
	var angle := Vector3(dir.x, 0.0, dir.z).normalized().angle_to(Vector3.RIGHT)
	for pair in [[edge, 1.5, 0.7], [core, 1.0, 1.0]]:
		var tex: Texture2D = pair[0]
		var width: float = pair[1]
		var alpha: float = pair[2]
		var mi := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(length, width)
		quad.subdivide_width = 0
		mi.mesh = quad
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = tex
		mat.albedo_color = Color(tint.r, tint.g, tint.b, alpha)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.no_depth_test = false
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.add_to_group("guardian_fx")
		parent.add_child(mi)
		mi.global_position = Vector3(mid.x, 0.07, mid.z)
		mi.rotation = Vector3(-PI * 0.5, angle, 0)
		var tw := mi.create_tween()
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.3).set_delay(0.22)
		tw.tween_callback(mi.queue_free)


## 拳扫的弧光：贴地一小段，0.2 秒淡出。
static func slash(parent: Node, pos: Vector3, facing: Vector3, tint: Color,
		variant: String = "") -> void:
	if parent == null:
		return
	var tex := _tex("beam_edge", variant)
	if tex == null:
		return
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.8, 0.9)
	mi.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = tex
	mat.albedo_color = Color(tint.r, tint.g, tint.b, 0.85)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var angle := Vector3(facing.x, 0.0, facing.z).normalized().angle_to(Vector3.RIGHT)
	mi.global_position = Vector3(pos.x, 0.08, pos.z)
	mi.rotation = Vector3(-PI * 0.5, angle, 0.0)
	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.2)
	tw.tween_callback(mi.queue_free)


## 出生/受击的尘土。
static func dust(parent: Node, pos: Vector3, variant: String = "") -> void:
	if parent == null:
		return
	var tex := _tex("dust", variant)
	if tex == null:
		return
	var s := _sprite(tex, 0.03)
	s.position = Vector3(pos.x, 0.3, pos.z)
	s.modulate = Color(1, 1, 1, 0.8)
	parent.add_child(s)
	var tw := s.create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "position:y", 1.1, 0.7)
	tw.tween_property(s, "modulate:a", 0.0, 0.7)
	tw.chain().tween_callback(s.queue_free)


## 死亡后留在原地的碎石堆（2 秒后淡出）。
static func rubble(parent: Node, pos: Vector3, variant: String = "") -> void:
	if parent == null:
		return
	var tex := _tex("rubble", variant)
	if tex == null:
		return
	var s := _sprite(tex, 0.03, true)
	s.position = Vector3(pos.x, 0.04, pos.z)
	s.modulate = Color(1, 1, 1, 0.95)
	parent.add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, 1.0).set_delay(2.0)
	tw.tween_callback(s.queue_free)


## 播放四护法各自的专属特效（资源在 fx/guardian/<variant>/<name>_NN.png）。
## flat = 平铺在地面（环 / 裂痕 / 法阵），false = 面向镜头（飞出的面具 / 烟雾）。
static func themed(name: String, parent: Node, pos: Vector3, variant: String,
		pixel: float = 0.02, flat: bool = true, tint: Color = Color.WHITE) -> void:
	if parent == null or variant == "":
		return
	var frames := _frames(name, 12, variant)
	if frames.is_empty():
		return
	var s := AnimatedSprite3D.new()
	var af := SpriteFrames.new()
	if not af.has_animation("default"):
		af.add_animation("default")
	for f in frames:
		af.add_frame("default", f)
	af.set_animation_speed("default", 14.0)
	af.set_animation_loop("default", false)
	s.sprite_frames = af
	s.animation = "default"
	s.billboard = BaseMaterial3D.BILLBOARD_DISABLED if flat else BaseMaterial3D.BILLBOARD_ENABLED
	if flat:
		s.rotation.x = -PI * 0.5
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.cast_shadow = 0
	s.pixel_size = pixel
	s.modulate = tint
	s.add_to_group("guardian_fx")
	parent.add_child(s)
	s.global_position = Vector3(pos.x, 0.07, pos.z)
	s.play("default")
	var life := 0.12 + float(frames.size()) / 14.0
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, 0.3).set_delay(maxf(0.05, life - 0.3))
	tw.tween_callback(s.queue_free)
