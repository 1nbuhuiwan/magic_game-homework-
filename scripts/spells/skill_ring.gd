class_name SkillRing
extends MeshInstance3D
## 范围技能的扩散圈。
##
## **必须贴在地上。** 以前这里是个 Sprite3D 广告牌，而广告牌是**竖着**朝相机的：
## 一个圆环只有上半截露在地面之上，看着像一道很大的弧从头顶飘过去；
## 又因为它待在施法位置上不动，主角一往前走，它就越来越远 ——
## 表现就是"旁边出现一个很大的特效，走远了它还不跟着我"。
## 范围圈要的是"我身边这一圈有多大"，只有躺平才读得出来。
##
## 躺平之后就不是广告牌了，所以**放大可以直接改 scale**（广告牌会丢掉缩放）。

const RING_TEXTURE := preload("res://assets/sprites/ring.png")

var _mat: StandardMaterial3D
var _base_alpha := 1.0


static func spawn(at: Vector3, radius: float, color: Color = Color(1.0, 0.9, 0.55)) -> void:
	var parent := Engine.get_main_loop()
	var tree := parent as SceneTree
	if tree == null or tree.current_scene == null:
		return
	var node := SkillRing.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(radius * 2.0, radius * 2.0)
	node.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = RING_TEXTURE
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = color
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node._mat = mat
	node._base_alpha = color.a
	# 侧视海洋（游泳模式）：圈要正对相机（X/Y 平面），否则从侧面看只是一条线。
	# 其它关卡照旧贴地（绕 X 转 -90°）。
	if PlayerEffects.swimming:
		node.transform = Transform3D(Basis.IDENTITY, Vector3.ZERO)
		tree.current_scene.add_child(node)
		node.global_position = at
		node.rotation = Vector3.ZERO
	else:
		node.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO)
		tree.current_scene.add_child(node)
		node.global_position = at + Vector3.UP * 0.05
	node.scale = Vector3(0.25, 0.25, 0.25)

	var tween := node.create_tween()
	tween.set_parallel(true)
	tween.tween_property(node, "scale", Vector3.ONE, 0.32)
	tween.tween_method(node._set_alpha, 1.0, 0.0, 0.36)
	tween.chain().tween_callback(node.queue_free)


func _set_alpha(v: float) -> void:
	var c := _mat.albedo_color
	c.a = _base_alpha * v
	_mat.albedo_color = c
