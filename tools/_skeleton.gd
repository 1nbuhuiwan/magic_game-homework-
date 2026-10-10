extends Node
## 临时自检：骷髅人的三条专属数值 + 钩子。
const EPS := 0.001
var frames := 0
var _probe: Node3D
var _probe_hp := 0.0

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
		# 骨龄：击杀补新骨压回去
		HeroStats.setup("skeleton")
		_shot("bone_age", 55.0)
		HeroStats._on_enemy_died(null, Vector3.ZERO)
		_check("击杀补新骨，骨龄降（55 → %.0f）" % HeroStats.value("bone_age"),
				HeroStats.value("bone_age") < 55.0)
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
		_check("变回来之后开始打得到它（血量 %.1f → %.1f）"
				% [_probe_hp, _probe.health], _probe.health < _probe_hp)
		get_tree().quit()

func _spawn_probe() -> Node3D:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var slime: Node3D = load("res://scenes/enemies/slime.tscn").instantiate()
	get_tree().current_scene.add_child(slime)
	slime.global_position = player.global_position + Vector3(4.0, 0.0, 0.0)
	return slime
