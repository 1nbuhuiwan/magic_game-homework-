extends Node
## 临时：进第一关、直接放出 BOSS，拍一张顶部 HUD 看看血条和名字对不对齐。
var frames := 0
var _lvl: Node

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	var node: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(node)
	get_tree().current_scene = node

func _key_event(down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_K
	ev.pressed = down
	Input.parse_input_event(ev)

func _process(_d: float) -> void:
	frames += 1
	if frames == 10:
		# 把「连锁闪电」祝成祝福并附到杖上，验证普通攻击会不会带动它
		SpellBook.set_blessed("chain_lightning", true)
		SpellBook.attach_scroll("chain_lightning", 0)
		print("[诊断] 杖上 = %s" % str(SpellBook.weapon_scrolls))
		# 再装一张普通卷轴，等着用 K 键放
		SpellBook.equip_scroll("flame_cloak")
		SpellBook.active_slot = SpellBook.equipped.find("flame_cloak")
		print("[诊断] 装备栏 = %s，出战格 = %d" % [str(SpellBook.equipped), SpellBook.active_slot])
	elif frames == 60:
		print("[诊断] 连锁闪电冷却 = %.2f（>0 = 普通攻击带动了它）"
			% float(SpellBook.cooldowns.get("chain_lightning", 0.0)))
	elif frames == 65:
		# 真的塞一个 K 键按下事件进队列（Input.action_press 会赶不上 just_pressed 那一帧）
		_key_event(true)
	elif frames == 67:
		_key_event(false)
	elif frames == 70:
		print("[诊断] 按 K 之后 烈焰披风 x%d（=0 说明 K 键真的接到了）"
			% SpellBook.scroll_count("flame_cloak"))
	elif frames == 72:
		SpellBook.equip_scroll("tide_pulse")
		SpellBook.active_slot = SpellBook.equipped.find("tide_pulse")
	elif frames == 76:
		var hud2 := get_tree().current_scene.get_node_or_null("HUD")
		print("[诊断] 出战格装卷轴时，技能格标签 = %s（应该是 K），图标 = %s"
			% [hud2._skill_tags[3].text, str(hud2._skill_icons[3].texture)])
	elif frames == 15:
		# 关卡默认把怪撒在 30 米开外，主法师够不着。放一只贴脸的，
		# 这样它的自动攻击（普通攻击）就会真的打出去。
		var slime: Node3D = load("res://scenes/enemies/slime.tscn").instantiate()
		get_tree().current_scene.add_child(slime)
		var p := get_tree().get_first_node_in_group("player") as Node3D
		slime.global_position = p.global_position + Vector3(3.0, 0.0, 0.0)
		print("[诊断] 贴脸放了一只史莱姆")
	elif frames == 40:
		_lvl = get_tree().get_first_node_in_group("level")
		_lvl.phase = 1                    # Phase.BOSS
		_lvl._spawn_boss()
	elif frames == 80:
		var nm: Node = null
		var hud := get_tree().current_scene.get_node_or_null("HUD")
		print("[诊断] HUD=%s" % str(hud))
		if hud != null:
			var panel = hud._boss_panel
			print("[诊断] boss_panel 可见=%s 位置=%s 大小=%s"
				% [panel.visible, str(panel.global_position), str(panel.size)])
			for c in panel.get_children():
				print("[诊断]  子 %s type=%s 位置=%s 大小=%s 文本=%s"
					% [c.name, c.get_class(), str(c.position), str(c.size),
						str(c.text) if "text" in c else "-"])
		# 拍去 user:// —— 这只是诊断用的临时图，别往仓库里掉。
		get_viewport().get_texture().get_image().save_png("user://_boss_shot.png")
		print("[截图] user://_boss_shot.png")
		get_tree().quit()
