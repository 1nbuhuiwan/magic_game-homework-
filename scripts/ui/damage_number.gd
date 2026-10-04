class_name DamageNumber
extends Label3D
## 飘字伤害。
##
## 用 Label3D 而不是 2D 控件：它挂在 3D 世界里，位置自然跟着敌人走，
## billboard + fixed_size 让它在任何相机角度下都正对屏幕、大小恒定。


static func spawn(parent: Node, at: Vector3, amount: float,
		color: Color = Color(1.0, 0.95, 0.85)) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var node := DamageNumber.new()
	node.text = str(int(round(amount)))
	node.font_size = 64
	node.outline_size = 16
	node.pixel_size = 0.0045
	node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	node.no_depth_test = true
	node.modulate = color
	parent.add_child(node)
	node.global_position = at

	var tween := node.create_tween()
	tween.set_parallel(true)
	tween.tween_property(node, "position:y", at.y + 1.3, 0.55)
	tween.tween_property(node, "modulate:a", 0.0, 0.45).set_delay(0.2)
	tween.chain().tween_callback(node.queue_free)
