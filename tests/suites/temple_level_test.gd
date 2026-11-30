extends Node
## 圣殿元进度/难度/场景冒烟。
var _fails := 0

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	TempleProgress.reset()
	_check(TempleProgress.cleared_count() == 0, "初始无通关维度")
	TempleProgress.mark_cleared("forest")
	TempleProgress.mark_cleared("desert")
	_check(TempleProgress.cleared_count() == 2, "通关 2 个维度")
	_check(is_equal_approx(TempleProgress.max_health_bonus(), 20.0), "森林能力 +20 生命")
	_check(is_equal_approx(TempleProgress.damage_bonus(), 0.12), "沙漠能力 +12% 伤害")
	_check(is_equal_approx(TempleProgress.boss_power_scale(), 1.48), "2 通关时圣殿强度 1.48")
	var data := TempleProgress.to_dict()
	TempleProgress.reset()
	TempleProgress.from_dict(data)
	_check(TempleProgress.cleared_count() == 2, "圣殿进度可保存/恢复")

	Dimensions.select("forest")
	Mage.set_loadout(0)
	HeroStats.setup("")
	GameState.reset_all()
	TempleProgress.source_dimension = "forest"
	TempleProgress.in_temple = true
	var temple: Node3D = load("res://scenes/temple/temple.tscn").instantiate() as Node3D
	add_child(temple)
	await get_tree().create_timer(0.4).timeout
	_check(TempleProgress.in_temple, "圣殿场景标记 in_temple")
	_check(is_equal_approx(GameState.max_health, 120.0), "圣殿内生命上限 100+20")
	_check(get_tree().get_first_node_in_group("boss") != null, "圣殿生成 BOSS")
	var boss := get_tree().get_first_node_in_group("boss")
	_check(boss != null and is_equal_approx(float(boss.get("power_scale")), 1.48), "BOSS 强度按通关数")
	_check(is_equal_approx(PlayerEffects.damage_scale(), 1.12), "圣殿伤害 +12%")
	if boss != null:
		boss.take_damage(99999.0, Vector3.ZERO, 0.0, Color.WHITE)
		await get_tree().physics_frame
		_check(TempleProgress.temple_cleared, "击杀圣殿 BOSS 记录通关")
	temple.queue_free()
	TempleProgress.reset()
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()

func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
