extends Node
## 临时：长时间真打（走位 + K + Q），盯画面里有没有"很大一块发白"的东西。
## 这个就是靠它把"范围圈竖着立起来"那个 bug 抓出来的 ——
## 竖着的圆环只有上半截露在地面上，看着就是一道很大的弧。
const LEVEL := "res://scenes/world/dimension_level.tscn"
var frames := 0
var _player: Node3D
var shots := 0

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	Dimensions.select("desert")
	Mage.set_hero(Dimensions.hero_mage("desert"))
	HeroStats.setup("skeleton")
	GameState.reset_all()
	get_tree().change_scene_to_file(LEVEL)

func _key(action: String, down: bool) -> void:
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)

func _kpress() -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_K
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := InputEventKey.new()
	up.physical_keycode = KEY_K
	up.pressed = false
	Input.parse_input_event(up)

func _qpress() -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_Q
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := InputEventKey.new()
	up.physical_keycode = KEY_Q
	up.pressed = false
	Input.parse_input_event(up)

func _process(_d: float) -> void:
	frames += 1
	if frames < 30:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
		return
	# 一直往右走
	if frames == 40:
		_key("move_right", true)
	# 每 1 秒挥一刀，每 5 秒放一次腐坏魔法
	if frames % 60 == 0:
		_kpress()
	if frames % 300 == 0:
		_qpress()
	# 每 5 帧量一下画面里"发白"的像素占比：正常斩击只占很小一块，
	# 要是突然出现一大片，那就是那个"很大的特效"。只在破纪录时存图。
	if frames % 5 == 0 and frames > 120:
		_measure()
	# 每 2.5 秒报一次场上有哪些特效
	if frames % 150 == 0:
		_report()
	if frames > 1700:
		get_tree().quit()

var _best := 0.0

## 把画面缩到 160x90 数"亮且不黄（不是地面）"的像素，占比破纪录就存图。
func _measure() -> void:
	var img := get_viewport().get_texture().get_image()
	img.resize(160, 90, Image.INTERPOLATE_BILINEAR)
	var bright := 0
	for y in 90:
		for x in 160:
			var c := img.get_pixel(x, y)
			# 地面是黄绿的（蓝通道低），这里只数接近白的
			if c.r > 0.72 and c.g > 0.72 and c.b > 0.60:
				bright += 1
	var ratio := float(bright) / (160.0 * 90.0)
	if ratio > _best + 0.004:
		_best = ratio
		img.save_png("user://big_%02d.png" % shots)
		print("[大特效?] 第%d帧 发白占比 %.2f%% → 存成 big_%02d.png 主角%s"
				% [frames, ratio * 100.0, shots, str(_player.global_position)])
		shots += 1

func _report() -> void:
	var items: Array[String] = []
	for n in get_tree().get_nodes_in_group("fx_slash"):
		var fx := n as MeshInstance3D
		items.append("斩击 缩放%.2f 距%.1f米" % [fx.scale.x,
				fx.global_position.distance_to(_player.global_position)])
	for c in get_tree().current_scene.get_children():
		if c is SkillRing:
			var sr := c as Node3D
			items.append("扩散圈 缩放%.2f 距%.1f米" % [sr.scale.x,
					sr.global_position.distance_to(_player.global_position)])
		elif c is Phantom:
			items.append("幻影 距%.1f米" % (c as Node3D).global_position.distance_to(
					_player.global_position))
	print("第%4d帧 主角%s  ｜ %s" % [frames, str(_player.global_position),
			" ;; ".join(items) if not items.is_empty() else "（没有特效）"])
