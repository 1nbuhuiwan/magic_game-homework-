class_name CameraUtil
extends RefCounted
## 相机换算工具。
##
## 2.5D 里"角色朝左还是朝右"取决于屏幕，而不是世界坐标：
## 相机一转，"屏幕左边"对应的世界方向就变了。
## 所以凡是涉及左右朝向、相对移动的地方，都从这里取方向，别自己写死 X 轴。


static func get_camera() -> Camera3D:
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		return (loop as SceneTree).root.get_camera_3d()
	return null


## 屏幕右方向，压平到地面。
static func screen_right() -> Vector3:
	var cam := get_camera()
	if cam == null:
		return Vector3.RIGHT
	var b := cam.global_transform.basis
	return Vector3(b.x.x, 0.0, b.x.z).normalized()


## 屏幕上方（画面里"往里走"）方向，压平到地面。
static func screen_forward() -> Vector3:
	var cam := get_camera()
	if cam == null:
		return Vector3.FORWARD
	var b := cam.global_transform.basis
	return Vector3(-b.z.x, 0.0, -b.z.z).normalized()


## 把世界方向换算到屏幕空间：x 朝右为正，y 朝上为正。
static func to_screen_space(world_direction: Vector3) -> Vector2:
	var d := Vector3(world_direction.x, 0.0, world_direction.z)
	if d.length_squared() < 0.0001:
		return Vector2.ZERO
	d = d.normalized()
	return Vector2(d.dot(screen_right()), d.dot(screen_forward()))


## 判断某个世界方向在屏幕上是不是朝左。
static func faces_left(world_direction: Vector3) -> bool:
	return to_screen_space(world_direction).x < 0.0
