extends Node
## 弹速成长/封顶 + 高弹速防穿透自测。

var _fails := 0


class Dummy extends CharacterBody3D:
	var hit := false

	func take_damage(_amount: float, _dir: Vector3, _knockback: float, _color) -> void:
		hit = true


func _ready() -> void:
	_check(is_equal_approx(Progression.projectile_speed(20.0, 1), 20.0), "1 级用基础弹速 20")
	_check(Progression.projectile_speed(20.0, 10) > 20.0, "10 级弹速提升")
	_check(is_equal_approx(Progression.projectile_speed(20.0, 999), 34.0), "弹速封顶 34")
	_check(is_equal_approx(Progression.projectile_speed(24.0, 999), 34.0), "高基础也封顶 34")

	var dummy := Dummy.new()
	dummy.collision_layer = 4
	dummy.collision_mask = 0
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.5
	capsule.height = 2.0
	col.shape = capsule
	dummy.add_child(col)
	add_child(dummy)
	dummy.global_position = Vector3(0, 1, 6)
	# 新 body 的碰撞形状要过一帧才进物理空间。
	await get_tree().physics_frame
	await get_tree().physics_frame

	var proj: Area3D = load("res://scenes/spells/magic_bolt.tscn").instantiate() as Area3D
	add_child(proj)
	proj.global_position = Vector3(0, 1, 0)
	proj.launch(Vector3(0, 0, 1), 10.0, 2.0, 120.0)
	proj.set_physics_process(false)
	await get_tree().physics_frame
	proj._physics_process(0.1)
	_check(dummy.hit, "120m/s 单帧 12m 仍命中（防穿透）")

	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
