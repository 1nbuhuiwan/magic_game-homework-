extends Node
## 临时：进沙漠、贴脸放一只怪、手动砍一刀，拍下斩击特效。
const LEVEL := "res://scenes/world/dimension_level.tscn"
var frames := 0
var _caster: Node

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

func _process(_d: float) -> void:
	frames += 1
	if frames == 30:
		var player := get_tree().get_first_node_in_group("player") as Node3D
		var enemy: Node3D = load("res://scenes/enemies/slime.tscn").instantiate()
		get_tree().current_scene.add_child(enemy)
		enemy.global_position = player.global_position + Vector3(4.0, 0.0, 0.0)
		enemy.health = 500.0
		_caster = player.get_node("SpellCaster")
		_caster._facing = Vector3(0.0, 0.0, -1.0)   # 朝正前方，敌人在右边
	elif frames == 40:
		# 走真实输入通路：按一下 K
		_key(true)
	elif frames == 42:
		_key(false)
	elif frames >= 43 and frames <= 58 and frames % 2 == 1:
		var nodes := get_tree().get_nodes_in_group("fx_slash")
		var info: Array[String] = []
		for n in nodes:
			info.append("(%.1f,%.1f) 缩放%.2f 角度%.0f°" % [n._at.x, n._at.z, n.scale.x,
					rad_to_deg(n._dir_angle)])
		print("第%d帧：%d 个斩击  %s" % [frames, nodes.size(), " | ".join(info)])
	elif frames == 46:
		get_viewport().get_texture().get_image().save_png("user://_slash.png")
		print("[截图] user://_slash.png")
		for c in get_tree().current_scene.get_children():
			if c is Sprite3D or c is MeshInstance3D:
				print("  场景直接子节点：%s (%s) 位置=%s 缩放=%s" % [c.name, c.get_class(),
						str(c.global_position), str(c.scale)])
		var p2 := get_tree().get_first_node_in_group("player") as Node3D
		for c in p2.get_children():
			if c is Sprite3D or c is MeshInstance3D:
				print("  玩家子节点：%s (%s) 缩放=%s" % [c.name, c.get_class(), str(c.scale)])
	elif frames == 60:
		get_tree().quit()

func _key(down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_K
	ev.pressed = down
	Input.parse_input_event(ev)
