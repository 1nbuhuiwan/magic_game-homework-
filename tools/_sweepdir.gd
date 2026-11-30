extends Node3D
## 近战表现**方向**检查：俯视相机（world +X = 画面右、world -Z = 画面上）。
##
## 分别朝 +X / -X / -Z 挥一刀，量出亮像素质心，和“攻击方向 2m 处”的投影点比：
## 落在同一边、且偏差在容差内才算过 —— 直接证明弧光画在攻击方向而不是背后。
## （前四轮缺的就是这种“方向感知”的验证：只数了有没有、白不白，没数在哪边。）
##
## 每一帧都存到 res://build/_probe/sweep_dir_*.png，方便人肉抽查。
const OUT_DIR := "res://build/_probe"
## 质心允许的偏差（像素）。画面约 49 px/米，100px ≈ 2m。
const TOLERANCE_PX := 100.0

var _cam: Camera3D
var _owner: Node3D


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.05, 0.06, 0.09))
	_run.call_deferred()


func _run() -> void:
	# 相机在代码里摆（.tscn 里手写 Transform3D 的轴序踩过坑）
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.position = Vector3(0, 12, 0)
	_cam.rotation_degrees = Vector3(-90, 0, 0)
	_cam.far = 80.0
	_cam.current = true
	_owner = Node3D.new()
	add_child(_owner)
	await RenderingServer.frame_post_draw
	var ok := true
	var dirs: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1)]
	for dir in dirs:
		if not await _measure(dir):
			ok = false
	print("TEST %s  近战表现始终画在攻击方向（+X / -X / -Z 三次）" % ["PASS" if ok else "FAIL"])
	get_tree().quit()


func _measure(dir: Vector3) -> bool:
	for n in get_tree().get_nodes_in_group("fx_melee"):
		n.queue_free()
	await RenderingServer.frame_post_draw
	var fx := MeleeSweepFx.spawn(_owner, dir, 2.6)
	# 冻住生命周期：首次渲染可能卡一下，不冻的话 0.15 秒的节点会在抓帧前自己释放
	fx.set_process(false)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var tag := "%s%s" % ["x" if dir.x != 0.0 else "z", "p" if dir.x + dir.z > 0.0 else "n"]
	img.save_png("%s/sweep_dir_%s.png" % [OUT_DIR, tag])
	var w := img.get_width()
	var h := img.get_height()
	var sx := 0.0
	var sy := 0.0
	var n := 0
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			if c.r + c.g + c.b > 1.6:
				sx += float(x)
				sy += float(y)
				n += 1
	var expected := _cam.unproject_position(_owner.global_position + dir.normalized() * 2.0)
	var got := Vector2(sx / maxf(float(n), 1.0), sy / maxf(float(n), 1.0))
	var off := got.distance_to(expected)
	var ok := n > 50 and off < TOLERANCE_PX
	print("  方向(%+.0f,%+.0f) 亮像素 %5d  质心(%.0f,%.0f)  期望(%.0f,%.0f)  偏差 %.1fpx  %s"
			% [dir.x, dir.z, n, got.x, got.y, expected.x, expected.y, off,
			"OK" if ok else "WRONG"])
	return ok
