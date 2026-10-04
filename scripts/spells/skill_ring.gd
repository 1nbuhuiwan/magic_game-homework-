class_name SkillRing
extends Sprite3D
## 范围技能的扩散圈。
##
## 广告牌会把节点缩放丢掉，所以放大只能改 pixel_size，不能改 scale。

const RING_TEXTURE := preload("res://assets/sprites/ring.png")


static func spawn(at: Vector3, radius: float, color: Color = Color(1.0, 0.9, 0.55)) -> void:
	var parent := Engine.get_main_loop()
	var tree := parent as SceneTree
	if tree == null or tree.current_scene == null:
		return
	var node := SkillRing.new()
	node.texture = RING_TEXTURE
	node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	node.cast_shadow = 0
	node.modulate = color
	# 贴图 64 像素宽，world 宽度 = 64 * pixel_size，要铺满直径 2*radius。
	var full := radius / 32.0
	node.pixel_size = full * 0.25
	tree.current_scene.add_child(node)
	node.global_position = at + Vector3.UP * 0.05

	var tween := node.create_tween()
	tween.set_parallel(true)
	tween.tween_property(node, "pixel_size", full, 0.32)
	tween.tween_property(node, "modulate:a", 0.0, 0.36)
	tween.chain().tween_callback(node.queue_free)
