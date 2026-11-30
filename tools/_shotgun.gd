extends Node
## 临时：拍"扇形 → 圆"的升级过程。强制在几个等级各放一次弹幕，各拍一张。
const SHOTS := [
	{"level": 2, "file": "user://_sg_3.png"},
	{"level": 6, "file": "user://_sg_7.png"},
	{"level": 14, "file": "user://_sg_15.png"},
	{"level": 22, "file": "user://_sg_21.png"},
]
var frames := 0
var idx := -1
var _caster: Node

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	var node: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(node)
	get_tree().current_scene = node

func _process(_d: float) -> void:
	frames += 1
	if frames < 30:
		return
	# 每 24 帧推进一张：清场 → 定级 → 放一次 → 等 16 帧（弹丸飞出去）→ 拍
	var phase := (frames - 30) % 24
	if phase == 0:
		idx += 1
		if idx >= SHOTS.size():
			get_tree().quit()
			return
		var p := get_tree().get_first_node_in_group("player") as Node3D
		_caster = p.get_node("SpellCaster")
		var pc := get_tree().get_first_node_in_group("projectile_container")
		if pc != null:
			for c in pc.get_children():
				c.queue_free()
		GameState.level = int(SHOTS[idx]["level"])
		_caster._facing = CameraUtil.screen_forward().normalized()
		_caster._aim_target = null
		_caster._cast(Mage.primary_spell(), 1.0)
		print("[拍] %s 级 %d → %d 发" % [SHOTS[idx]["file"], GameState.level,
				Progression.projectile_count(1, GameState.level)])
	elif phase == 16:
		get_viewport().get_texture().get_image().save_png(str(SHOTS[idx]["file"]))
