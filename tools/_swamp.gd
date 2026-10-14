extends Node
## 泥人（沼泽）自检：三条数值 + 伤害吸收 + 干裂/稀泥 + 养分 + Q + 减速 + 关卡集成。
##
## 前半直接操作 HeroStats（纯数值），后半实例化真实的沼泽关卡，确认
## tick 真的被分发、Q 在真实场景里真的打得动、减速真的挂上了敌人。

const EPS := 0.01
const LEVEL := "res://scenes/world/dimension_level.tscn"

var frames := 0
var _probe_player: Node3D
var _phase := ""
var _probe_frames := 0
var _mud_at_start := -1.0
var _mud_checked := false
var _q_done := false
var _hero_frames := 0


func _ready() -> void:
	_setup.call_deferred()


func _setup() -> void:
	HeroStats.setup("mud")
	# 击杀补泥的判定要一个玩家节点；纯数值段先用这个替身。
	_probe_player = Node3D.new()
	_probe_player.add_to_group("player")
	add_child(_probe_player)


func _check(label: String, ok: bool) -> void:
	print("TEST %s  %s" % ["PASS" if ok else "FAIL", label])


func _tick(seconds: float) -> void:
	for _i in int(seconds * 60.0):
		HeroStats._tick_mud(1.0 / 60.0)


func _shot(id: String, v: float) -> void:
	HeroStats.stats[id] = v


func _process(_d: float) -> void:
	frames += 1
	if frames == 10:
		_run()
	if _phase == "hero":
		_enter_hero_phase()
	elif _phase == "probe":
		_poll()


func _run() -> void:
	HeroStats.setup("mud")   # 真实帧已经在跑 tick，先归位再断言开局值
	# 1. 三条数值建好，开局值
	_check("三条专属数值建好了", HeroStats.stats.size() == 3)
	_check("泥量开局 50", is_equal_approx(HeroStats.value("mud"), 50.0))
	_check("湿度开局 50", is_equal_approx(HeroStats.value("wet"), 50.0))
	_check("养分开局 0", is_equal_approx(HeroStats.value("humus"), 0.0))

	# 2. 伤害吸收：泥够先扣泥、血不掉；泥光了才漏到血
	_shot("mud", 50.0)
	GameState.reset_run()
	var hp := GameState.health
	GameState.damage_player(30.0)
	_check("泥够时先扣泥、血不掉（血 %.1f）" % GameState.health,
			is_equal_approx(GameState.health, hp))
	_check("泥量被扣掉（50 → %.1f）" % HeroStats.value("mud"),
			HeroStats.value("mud") < 10.0)
	GameState.damage_player(30.0)
	_check("泥光了才开始掉血（血 %.1f）" % GameState.health, GameState.health < hp)

	# 3. 减伤曲线：满泥 30%，没泥 0%
	_shot("mud", 100.0)
	_shot("wet", 50.0)
	var high := HeroStats.damage_taken_scale()
	_shot("mud", 0.0)
	var low := HeroStats.damage_taken_scale()
	_check("满泥减伤 30%%（挨打 ×%.2f）" % high, absf(high - 0.70) < EPS)
	_check("没泥不减伤（挨打 ×%.2f）" % low, absf(low - 1.00) < EPS)

	# 4. 太重走得慢
	_shot("mud", 100.0)
	var slow := HeroStats.move_scale()
	_shot("mud", 0.0)
	var fast := HeroStats.move_scale()
	_check("满泥走得慢（移速 ×%.2f）" % slow, absf(slow - 0.72) < EPS)
	_check("没泥正常速度（移速 ×%.2f）" % fast, absf(fast - 1.00) < EPS)

	# 5. 自然风干 + 湿度耦合
	_shot("mud", 80.0)
	_shot("wet", 50.0)
	_shot("humus", 0.0)
	_tick(1.0)
	_check("自然风干（1 秒后 %.1f < 80）" % HeroStats.value("mud"),
			HeroStats.value("mud") < 80.0)
	_shot("mud", 80.0)
	_shot("wet", 10.0)
	_shot("humus", 0.0)
	_tick(1.0)
	var d_dry := HeroStats.value("mud") - 80.0
	_shot("mud", 80.0)
	_shot("wet", 90.0)
	_shot("humus", 0.0)
	_tick(1.0)
	var d_wet := HeroStats.value("mud") - 80.0
	_check("干裂时风干更快（干 %+.1f / 湿 %+.1f）" % [d_dry, d_wet], d_dry < d_wet - 0.3)

	# 6. 干裂：攻速下降 + 状态提示
	_shot("wet", 10.0)
	_check("干裂降攻速（×%.2f）" % HeroStats.attack_scale(), HeroStats.attack_scale() < 0.9)
	_check("状态里报了干裂", HeroStats.status_text().contains("干裂"))

	# 7. 稀泥：移速下降 + 减伤砍半 + 状态提示
	_shot("wet", 90.0)
	_shot("mud", 100.0)
	_check("稀泥降移速（×%.2f）" % HeroStats.move_scale(), HeroStats.move_scale() < 0.95)
	_check("稀泥把减伤砍半（挨打 ×%.2f > 0.70）" % HeroStats.damage_taken_scale(),
			HeroStats.damage_taken_scale() > 0.80)
	_check("状态里报了稀泥", HeroStats.status_text().contains("稀泥"))

	# 8. 养分：攒着攻速快
	_shot("wet", 50.0)
	_shot("humus", 100.0)
	_check("满养分攻速提升（×%.2f）" % HeroStats.attack_scale(),
			HeroStats.attack_scale() > 1.30)
	_shot("humus", 0.0)
	_check("没养分攻速正常（×%.2f）" % HeroStats.attack_scale(),
			absf(HeroStats.attack_scale() - 1.0) < EPS)

	# 9. 养分过高会把泥烤干（发酵放热）
	_shot("mud", 80.0)
	_shot("humus", 0.0)
	_shot("wet", 50.0)
	_tick(1.0)
	var d_cool := HeroStats.value("mud") - 80.0
	_shot("mud", 80.0)
	_shot("humus", 100.0)
	_shot("wet", 50.0)
	_tick(1.0)
	var d_hot := HeroStats.value("mud") - 80.0
	_check("养分高会把泥烤干（凉 %+.1f / 热 %+.1f）" % [d_cool, d_hot], d_hot < d_cool - 0.3)

	# 10. 敌人属性推湿度：水加湿、火烤干、冰偏干
	_shot("wet", 50.0)
	HeroStats.apply_element_hit(Elements.Kind.WATER, 4.0)
	_check("水属性命中把湿度推高（50 → %.1f）" % HeroStats.value("wet"),
			HeroStats.value("wet") > 50.0)
	_shot("wet", 50.0)
	HeroStats.apply_element_hit(Elements.Kind.FIRE, 4.0)
	_check("火属性命中把湿度烤低（50 → %.1f）" % HeroStats.value("wet"),
			HeroStats.value("wet") < 50.0)
	_shot("wet", 50.0)
	HeroStats.apply_element_hit(Elements.Kind.ICE, 4.0)
	_check("冰属性命中让湿度偏干（50 → %.1f）" % HeroStats.value("wet"),
			HeroStats.value("wet") < 50.0)

	# 11. 击杀吞噬：近处补得多、远处补得少，都攒养分
	_probe_player.global_position = Vector3.ZERO
	_shot("mud", 50.0)
	_shot("humus", 0.0)
	HeroStats._on_enemy_died(null, Vector3(1.0, 0.0, 0.0))
	_check("近处击杀补泥（50 → %.1f）" % HeroStats.value("mud"),
			HeroStats.value("mud") > 55.0)
	_check("击杀攒养分（0 → %.1f）" % HeroStats.value("humus"),
			HeroStats.value("humus") > 5.0)
	_shot("mud", 50.0)
	HeroStats._on_enemy_died(null, Vector3(20.0, 0.0, 0.0))
	var far_gain := HeroStats.value("mud") - 50.0
	_check("远处击杀补得少（%+.1f < 近处 +10）" % far_gain, far_gain > 0.0 and far_gain < 8.0)

	# 12. 其他主角不受泥量影响（吸收放行 / 钩子不串台）
	HeroStats.setup("skeleton")
	_check("其他主角的伤害不被泥吸收", is_equal_approx(HeroStats.absorb_damage(30.0), 30.0))
	HeroStats.setup("mud")

	# 13. Q：泥沼吞噬
	GameState.mana = GameState.max_mana
	HeroStats._decay_cd = 0.0
	_shot("humus", 50.0)
	_shot("mud", 20.0)
	var fired := HeroStats.cast_mud_feast()
	_check("Q 放得出来", fired)
	_check("Q 回泥（20 → %.1f）" % HeroStats.value("mud"), HeroStats.value("mud") > 40.0)
	_check("Q 花掉养分（50 → %.1f）" % HeroStats.value("humus"),
			HeroStats.value("humus") < 35.0)
	_check("Q 进了冷却", not HeroStats.skill_ready())
	_check("冷却中按不出第二次", not HeroStats.cast_mud_feast())
	HeroStats._decay_cd = 0.0
	_shot("humus", 5.0)
	_check("养分不够放不出 Q", not HeroStats.cast_mud_feast())

	# 14. 沼泽维度接的是泥人
	Dimensions.select("swamp")
	_check("沼泽维度主角改成泥人", str(Dimensions.find("swamp").get("hero", "")) == "泥人")
	_check("分件指向 mud", Dimensions.hero_sprite("swamp") == "mud")
	var hero := Dimensions.hero_mage("swamp")
	_check("现造出来的主角分件是 mud", hero != null and hero.rig_sprite == "mud")
	var kinds: Array = Dimensions.theme().get("enemies", [])
	_check("沼泽刷怪池里有火属性（会烤干泥）", kinds.has(Elements.Kind.FIRE))
	_check("沼泽：重开本关回维度关卡",
			Dimensions.level_scene().ends_with("dimension_level.tscn"))

	_setup_swamp_level()


## 实例化真实的沼泽关卡（刷怪调快），验证：
##   1. 关卡自己认对主角（死亡重开走的就是这条路）；
##   2. 泥量在真实帧里会变（防 tick 没被分发）；
##   3. Q 在真实场景里打得到敌人、挂得上减速、回得了泥。
func _setup_swamp_level() -> void:
	# 替身玩家必须先从 group 里摘掉，否则 Q 会去找它而不是真主角。
	if is_instance_valid(_probe_player):
		_probe_player.remove_from_group("player")
		_probe_player.queue_free()
	Dimensions.select("swamp")
	Mage.set_loadout(0, -1)
	HeroStats.setup("")
	GameState.reset_all()
	var level: Node = load(LEVEL).instantiate()
	var lvl: Node = level.get_node("Level")
	lvl.spawn_interval_start = 0.5
	lvl.spawn_interval_end = 0.5
	lvl.max_enemies = 10
	get_tree().root.add_child(level)
	get_tree().current_scene = level
	_phase = "hero"


func _enter_hero_phase() -> void:
	_hero_frames += 1
	if _hero_frames < 5:
		return
	_check("进沼泽关卡后 HeroStats 自己认对主角", HeroStats.hero_id == "mud")
	_check("进沼泽关卡后 Mage 换成泥人",
			Mage.primary != null and Mage.primary.rig_sprite == "mud")
	_mud_at_start = HeroStats.value("mud")
	_phase = "probe"


func _poll() -> void:
	_probe_frames += 1
	if not _mud_checked and _probe_frames > 90:
		var delta := HeroStats.value("mud") - _mud_at_start
		_check("真实帧里泥量会变（1.5 秒 %+.1f）" % delta, delta < -0.3)
		_mud_checked = true
	if not _q_done and _probe_frames > 100:
		_do_q_probe()
	if _q_done and _probe_frames > 110:
		print("PROBE DONE")
		get_tree().quit()


func _do_q_probe() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var slime: Node3D = load("res://scenes/enemies/slime.tscn").instantiate()
	get_tree().current_scene.add_child(slime)
	slime.global_position = player.global_position + Vector3(1.5, 0.0, 0.0)
	slime.max_health = 300.0
	slime.health = 300.0
	var hp0: float = slime.health
	HeroStats.stats["humus"] = 50.0
	HeroStats._decay_cd = 0.0
	GameState.mana = GameState.max_mana
	var mud_before := HeroStats.value("mud")
	var fired := HeroStats.cast_mud_feast()
	_check("真实场景里 Q 放得出来", fired)
	_check("Q 在真实场景里打到了敌人（%.0f → %.0f）" % [hp0, slime.health],
			slime.health < hp0)
	_check("Q 把敌人减速了（slow=%.2f）" % slime.slow_scale,
			slime.is_slowed() and slime.slow_scale < 1.0)
	_check("Q 在真实场景里回了泥（%.1f → %.1f）" % [mud_before, HeroStats.value("mud")],
			HeroStats.value("mud") > mud_before)
	_q_done = true
