class_name Phantom
extends Sprite3D
## 低精神时出现的幻影。
##
## 它不属于 enemy 分组，所以自动施法不会打它 —— 它就是个骗眼睛的东西。
## 这是"精神崩溃"这个状态的招牌表现：玩家开始不能相信自己的画面。

const ENEMY_TEXTURE := preload("res://assets/sprites/enemy.png")


static func spawn(parent: Node, origin: Vector3, strength: float) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var node := Phantom.new()
	node.texture = ENEMY_TEXTURE
	node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	node.pixel_size = 0.02
	node.offset = Vector2(0, 24)
	node.modulate = Color(0.8, 0.64, 1.0, 0.7)
	node.cast_shadow = 0

	var angle := randf() * TAU
	var distance := randf_range(2.0, 3.6)
	parent.add_child(node)
	node.global_position = origin + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)

	var tween := node.create_tween()
	# 精神越糟，幻影消失得越快、也更频繁（间隔由 player.gd 控制）。
	tween.tween_property(node, "modulate:a", 0.0, lerpf(4.5, 2.2, clampf(strength, 0.0, 1.0)))
	tween.tween_callback(node.queue_free)
