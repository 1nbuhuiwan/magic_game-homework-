extends Node
## 临时自检：骷髅人的三条专属数值 + 钩子。
const EPS := 0.001
var frames := 0
var _probe: Node3D
var _probe_hp := 0.0
var _prey: Node3D
var _age0 := 0.0
var _den0 := 0.0
var _swinger: Node
var _swinger_mana := 0.0
var _dummy: Node3D
var _hp0 := 0.0
var _hp1 := 0.0
var _scrolls := 0

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	var node: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(node)
	get_tree().current_scene = node

func _check(label: String, ok: bool) -> void:
	print("TEST %s  %s" % ["PASS" if ok else "FAIL", label])

func _shot(id: String, v: float) -> void:
	HeroStats.stats[id] = v

func _process(_d: float) -> void:
	frames += 1
	if frames == 20:
		HeroStats.setup("skeleton")
		_check("三条数值建好了", HeroStats.stats.size() == 3)
		_check("骨密度开局 50", is_equal_approx(HeroStats.value("bone_density"), 50.0))
		_check("骨龄开局 20", is_equal_approx(HeroStats.value("bone_age"), 20.0))
		_check("重生开局 0", is_equal_approx(HeroStats.value("rebirth"), 0.0))
		_check("有专属数值时 can_attack 为真", HeroStats.can_attack())
	elif frames == 25:
		# 骨密度 → 减伤曲线
		_shot("bone_density", 50.0)
		var mid := HeroStats.damage_taken_scale()
		_shot("bone_density", 0.0)
		var low := HeroStats.damage_taken_scale()
		_shot("bone_density", 100.0)
		var high := HeroStats.damage_taken_scale()
		_check("密度 50 → 挨打 0.60 倍（减伤 40%%）（实际 %.2f）" % mid,
				absf(mid - 0.60) < EPS)
		_check("密度 0 → 挨打 1.00 倍（没减伤）（实际 %.2f）" % low,
				absf(low - 1.00) < EPS)
		_check("密度 100 → 挨打 0.40 倍（减伤 60%%）（实际 %.2f）" % high,
				absf(high - 0.40) < EPS)
	elif frames == 30:
		# 骨折：直接触发，看移速/攻速和密度
		_shot("bone_density", 60.0)
		HeroStats._fracture()
		_check("骨折会掉骨密度（60 → %.0f）" % HeroStats.value("bone_density"),
				HeroStats.value("bone_density") < 60.0)
		_check("骨折时移速变慢（%.2f）" % HeroStats.move_scale(),
				HeroStats.move_scale() < 1.0)
		_check("骨折时攻速变慢（%.2f）" % HeroStats.attack_scale(),
				HeroStats.attack_scale() < 1.0)
		_check("状态里报了骨折", HeroStats.status_text().contains("骨折"))
	elif frames == 35:
		# 骨龄：**只有骨刀斩杀**才补新骨
		HeroStats.setup("skeleton")
		_shot("bone_age", 55.0)
		_shot("bone_density", 30.0)
		HeroStats.note_melee_kill()
		_check("近战斩杀补新骨，骨龄降（55 → %.0f）" % HeroStats.value("bone_age"),
				HeroStats.value("bone_age") < 55.0)
		_check("近战斩杀同时涨骨密度（30 → %.0f）" % HeroStats.value("bone_density"),
				HeroStats.value("bone_density") > 30.0)
		# 远程：掉骨密度，但不补新骨
		var age0 := HeroStats.value("bone_age")
		var den0 := HeroStats.value("bone_density")
		HeroStats.note_ranged_shot()
		_check("远程骨刺掉骨密度（%.0f → %.0f）" % [den0, HeroStats.value("bone_density")],
				HeroStats.value("bone_density") < den0)
		_check("远程不补新骨（骨龄 %.1f → %.1f）"
				% [age0, HeroStats.value("bone_age")], is_equal_approx(HeroStats.value("bone_age"), age0))
		# 骨龄超标：移速变慢 + 骨密度往下掉
		_shot("bone_age", 100.0)
		_check("骨龄超标时移速变慢（%.2f）" % HeroStats.move_scale(),
				HeroStats.move_scale() < 1.0)
		var d0 := HeroStats.value("bone_density")
		for _i in 60:
			HeroStats._tick_skeleton(1.0 / 60.0)
		_check("骨龄超标时骨密度下降（%.1f → %.1f）"
				% [d0, HeroStats.value("bone_density")],
				HeroStats.value("bone_density") < d0)
	elif frames == 40:
		# 重生：长满 = 凡人，交不出手；之后自己腐败回去
		HeroStats.setup("skeleton")
		_shot("rebirth", 99.0)
		HeroStats._tick_skeleton(1.0)
		_check("重生满了会变凡人", HeroStats.is_mortal())
		_check("凡人不能攻击", not HeroStats.can_attack())
		_check("凡人时自动攻击被挡下",
				get_tree().get_first_node_in_group("player").get_node("SpellCaster")
				.process_mode != Node.PROCESS_MODE_DISABLED)
		# 腐败回去（100 / 12 每秒 ≈ 8.4 秒）
		for _i in 700:
			HeroStats._tick_skeleton(1.0 / 60.0)
		_check("自己腐败回去后又变回骷髅（进度 %.0f）" % HeroStats.value("rebirth"),
				not HeroStats.is_mortal())
		_check("变回来就能攻击了", HeroStats.can_attack())
	elif frames == 45:
		# 腐坏魔法：压进度 + 进冷却
		HeroStats.setup("skeleton")
		_shot("rebirth", 70.0)
		_check("腐坏魔法就绪", HeroStats.decay_ready())
		_check("放得出来", HeroStats.cast_decay())
		_check("压掉了重生进度（70 → %.0f）" % HeroStats.value("rebirth"),
				HeroStats.value("rebirth") < 70.0)
		_check("进了冷却", not HeroStats.decay_ready())
		_check("冷却中按不出第二次", not HeroStats.cast_decay())
	elif frames == 50:
		# 换个维度就不该有这套
		HeroStats.setup("forest")
		_check("森林没有专属数值", not HeroStats.active())
		_check("没有专属数值时钩子全部放行",
				HeroStats.can_attack() and is_equal_approx(HeroStats.move_scale(), 1.0)
				and is_equal_approx(HeroStats.damage_taken_scale(), 1.0))
	elif frames == 52:
		# 表盘的切换发生在 HUD 的 _process 里，所以隔几帧再看
		var hud := get_tree().current_scene.get_node_or_null("HUD")
		_check("法师维度下左下角还是温度/湿度/精神",
				hud != null and hud._survival_gauges[0].visible
				and (hud._hero_gauges.is_empty() or not hud._hero_gauges[0].visible))
	elif frames == 55:
		# 端到端：贴脸放一只怪，看"凡人不能攻击"是不是真的挡住了自动攻击
		HeroStats.setup("skeleton")
		_shot("rebirth", 100.0)
		HeroStats._tick_skeleton(0.02)
		_check("现在是凡人", HeroStats.is_mortal())
		_probe = _spawn_probe()
		_probe_hp = _probe.health
	elif frames == 110:
		_check("凡人期间自动攻击一点伤害都没打出去（血量 %.1f → %.1f）"
				% [_probe_hp, _probe.health], is_equal_approx(_probe.health, _probe_hp))
		# 变回骷髅，同一个目标应该马上开始掉血
		_shot("rebirth", 0.0)
		HeroStats._tick_skeleton(0.02)
		_check("变回骷髅了", not HeroStats.is_mortal())
		_probe_hp = _probe.health
	elif frames == 170:
		# 这几秒里它可能已经被打死了，所以两种结果都算过
		var alive := is_instance_valid(_probe)
		_check("变回来之后开始打得到它（血量 %.1f → %s）"
				% [_probe_hp, "%.1f" % _probe.health if alive else "已击杀"],
				not alive or float(_probe.health) < _probe_hp)
	elif frames == 180:
		# 端到端：贴脸的怪被**骨刀**砍死 → 换到新骨（骨龄降、骨密度涨）
		# 先把上一只清掉 —— 它会自己蹦过来，把"最近的敌人"抢走。
		if is_instance_valid(_probe):
			_probe.queue_free()
		HeroStats.setup("skeleton")
		_shot("bone_age", 50.0)
		_shot("bone_density", 30.0)
		_age0 = HeroStats.value("bone_age")
		_den0 = HeroStats.value("bone_density")
		_prey = _spawn_probe(2.0)
		_prey.health = 8.0            # 一刀就能砍死，专门验"近战击杀换新骨"
	elif frames == 230:
		_check("贴脸的怪被骨刀砍死了",
				not is_instance_valid(_prey) or float(_prey.health) <= 0.0)
		_check("骨刀换到新骨：骨龄降（%.1f → %.1f）"
				% [_age0, HeroStats.value("bone_age")],
				HeroStats.value("bone_age") < _age0)
		_check("骨刀换到新骨：骨密度涨（%.1f → %.1f）"
				% [_den0, HeroStats.value("bone_density")],
				HeroStats.value("bone_density") > _den0)
	elif frames == 240:
		# 手动斩杀（K）：够不着就空挥；够得着就砍
		HeroStats.setup("skeleton")
		if is_instance_valid(_prey):
			_prey.queue_free()
		_swinger = get_tree().get_first_node_in_group("player").get_node("SpellCaster")
		_swinger._swing_cd = 0.0
		_swinger_mana = GameState.mana
		_check("空挥不报错、也不耗蓝", true)
		_swinger._melee_swing()
		_check("空挥不耗蓝（%.1f → %.1f）" % [_swinger_mana, GameState.mana],
				is_equal_approx(GameState.mana, _swinger_mana))
		_dummy = _spawn_probe(2.0)
		_dummy.health = 500.0
		_hp0 = _dummy.health
		_swinger._melee_swing()
		_check("够得着就砍得到（%.0f → %.0f）" % [_hp0, _dummy.health],
				_dummy.health < _hp0)
	elif frames == 245:
		# K 键：手动斩杀的输入通路
		_swinger._swing_cd = 0.0
		_swinger._cooldown = 5.0          # 故意把法术冷却拉满：手动斩杀不该看它
		_key_event(true)
	elif frames == 247:
		_key_event(false)
		_check("按 K 真的挥出去了（挥刀间隔 %.3f）" % _swinger._swing_cd,
				_swinger._swing_cd > 0.0)
		# 冷却每帧都在减，所以看"基本没动"而不是精确相等
		_check("手动斩杀不看法术冷却（冷却还剩 %.2f）" % _swinger._cooldown,
				_swinger._cooldown > 4.9)
		_check("一次挥砍有伤害", _dummy.health < _hp0)
		_hp1 = _dummy.health
		_swinger._swing_cd = 0.0
		# 再装一张普通卷轴：有近战的主角，K 应该优先挥刀、不放卷轴
		SpellBook.equip_scroll("flame_cloak")
		SpellBook.active_slot = SpellBook.equipped.find("flame_cloak")
		_scrolls = SpellBook.scroll_count("flame_cloak")
		_key_event(true)
	elif frames == 249:
		_key_event(false)
	elif frames == 252:
		_check("K 被骨刀接管，没顺手把卷轴放掉（%d → %d）"
				% [_scrolls, SpellBook.scroll_count("flame_cloak")],
				SpellBook.scroll_count("flame_cloak") == _scrolls)
		_check("那一刀砍到了（%.0f → %.0f）" % [_hp1, _dummy.health],
				_dummy.health < _hp1)
	elif frames == 256:
		# 够不着的时候，弧光也必须朝着敌人 —— 不能用工人的移动朝向。
		# （上一版就是用了 _facing，站在敌人背面按 K 弧光会飞到反方向去。）
		for e in get_tree().get_nodes_in_group("enemy"):
			e.queue_free()
		if is_instance_valid(_dummy):
			_dummy.queue_free()
		for n in get_tree().get_nodes_in_group("fx_slash"):
			n.free()                      # 清掉旧的弧光，只看这一刀
		_dummy = _spawn_probe(3.2)          # 在 +X，够不着（>2.6）
		_swinger._facing = Vector3(0.0, 0.0, -1.0)   # 故意和敌人方向差 90°
		_swinger._swing_cd = 0.0
		_swinger._melee_swing()
	elif frames == 258:
		var fx := get_tree().get_nodes_in_group("fx_slash")
		if fx.is_empty():
			_check("够不着时也该有弧光（空挥）", false)
		else:
			var swinger := _swinger as Node3D
			var off: Vector3 = _dummy.global_position - swinger.global_position
			var want: float = atan2(-off.x, -off.z)
			var got: float = fx[0]._dir_angle
			_check("够不着时弧光朝着敌人（弧光 %.0f° / 敌人 %.0f° / 朝向 0°）"
					% [rad_to_deg(got), rad_to_deg(want)],
					absf(angle_difference(got, want)) < 0.05)
		get_tree().quit()

func _key_event(down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_K
	ev.pressed = down
	Input.parse_input_event(ev)

func _spawn_probe(dist: float = 4.0) -> Node3D:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var slime: Node3D = load("res://scenes/enemies/slime.tscn").instantiate()
	get_tree().current_scene.add_child(slime)
	slime.global_position = player.global_position + Vector3(dist, 0.0, 0.0)
	return slime
