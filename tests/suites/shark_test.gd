extends Node
## 鲨鱼娘（海洋）测试：三条数值 + 耦合 + Q + 酸液 + 缺氧后果 + 喷酸怪挂载。
##
## 直接操作 HeroStats，不依赖真的打斗；最后确认海洋维度确实把喷酸怪加进刷怪池。

const EPS := 0.01

var frames := 0

## 集成阶段：进海洋维度等喷酸怪。
const LEVEL := "res://scenes/world/dimension_level.tscn"
var _phase := ""
var _acid_frames := 0
var _found_acid := false
var _oxy_at_start := -1.0
var _oxy_checked := false
var _hero_frames := 0


func _ready() -> void:
	_setup.call_deferred()


func _setup() -> void:
	HeroStats.setup("shark")


func _check(label: String, ok: bool) -> void:
	print("TEST %s  %s" % ["PASS" if ok else "FAIL", label])


func _tick(seconds: float) -> void:
	var steps := int(seconds * 60.0)
	for _i in steps:
		HeroStats._tick_shark(1.0 / 60.0)


func _shot(id: String, v: float) -> void:
	HeroStats.stats[id] = v


func _process(_d: float) -> void:
	frames += 1
	if frames == 10:
		_run()
	if _phase == "hero":
		_enter_hero_phase()
	if _phase == "acid":
		_poll_acid()


func _run() -> void:
	HeroStats.setup("shark")   # 真实帧已经在跑 tick，先归位再断言开局值
	# 1. 三条数值建好，开局都是 50
	_check("三条专属数值建好了", HeroStats.stats.size() == 3)
	_check("含氧量开局 50", is_equal_approx(HeroStats.value("oxygen"), 50.0))
	_check("水温开局 50", is_equal_approx(HeroStats.value("water_temp"), 50.0))
	_check("酸碱度开局 50", is_equal_approx(HeroStats.value("ph"), 50.0))

	# 2. 站着不动会掉氧（没有玩家节点 = 速度 0）
	_shot("oxygen", 60.0)
	_tick(1.0)
	_check("站着不动含氧量下降（60 → %.1f）" % HeroStats.value("oxygen"),
			HeroStats.value("oxygen") < 60.0)

	# 3. 缺氧后果：移速/攻速下降 + 屏幕扭曲
	_shot("oxygen", 10.0)
	_check("缺氧时移速下降（%.2f）" % HeroStats.move_scale(), HeroStats.move_scale() < 0.9)
	_check("缺氧时攻速下降（%.2f）" % HeroStats.attack_scale(), HeroStats.attack_scale() < 0.9)
	_check("缺氧会触发屏幕扭曲（%.2f）" % HeroStats.dizzy_amount(), HeroStats.dizzy_amount() > 0.1)
	_check("状态里报了缺氧", HeroStats.status_text().contains("缺氧"))

	# 4. 含氧过高 = 气泡病：持续掉血
	_shot("oxygen", 100.0)
	GameState.reset_run()
	var hp0 := GameState.health
	_tick(1.0)
	_check("气泡病持续掉血（%.1f → %.1f）" % [hp0, GameState.health], GameState.health < hp0)
	_check("状态里报了气泡病", HeroStats.status_text().contains("气泡病"))

	# 5. 水温 ↔ 含氧量耦合：冷让含氧量掉得慢、热让它掉得更快
	# （站着不动本身是 -2.6/s，所以这里比较"相对中性水温的差值"）
	_shot("water_temp", 50.0)
	_shot("oxygen", 50.0)
	_tick(1.0)
	var delta_neutral := HeroStats.value("oxygen") - 50.0
	_shot("water_temp", 0.0)
	_shot("oxygen", 50.0)
	_tick(1.0)
	var delta_cold := HeroStats.value("oxygen") - 50.0
	_check("水温过低让含氧量少掉（中性 %+.1f / 低温 %+.1f）" % [delta_neutral, delta_cold],
			delta_cold > delta_neutral + 0.3)
	_shot("water_temp", 100.0)
	_shot("oxygen", 50.0)
	_tick(1.0)
	var delta_hot := HeroStats.value("oxygen") - 50.0
	_check("水温过高让含氧量多掉（中性 %+.1f / 高温 %+.1f）" % [delta_neutral, delta_hot],
			delta_hot < delta_neutral - 0.3)

	# 6. 水温过高：冷却变慢 + 掉血
	_check("水温过高会拖慢施法（×%.2f）" % HeroStats.cast_cooldown_scale(),
			HeroStats.cast_cooldown_scale() > 1.5)
	GameState.reset_run()
	var hp1 := GameState.health
	_tick(1.0)
	_check("水温过高持续掉血（%.1f → %.1f）" % [hp1, GameState.health], GameState.health < hp1)

	# 7. 过酸 / 过碱都掉血
	_shot("water_temp", 50.0)
	_shot("ph", 10.0)
	GameState.reset_run()
	var hp2 := GameState.health
	_tick(1.0)
	_check("过酸掉血（%.1f → %.1f）" % [hp2, GameState.health], GameState.health < hp2)
	_check("状态里报了过酸", HeroStats.status_text().contains("过酸"))
	_shot("ph", 90.0)
	GameState.reset_run()
	var hp3 := GameState.health
	_tick(1.0)
	_check("过碱掉血（%.1f → %.1f）" % [hp3, GameState.health], GameState.health < hp3)
	_check("状态里报了过碱", HeroStats.status_text().contains("过碱"))

	# 8. 酸液命中把 pH 往酸侧推
	_shot("ph", 50.0)
	HeroStats.apply_acid_hit(8.0)
	_check("中一发酸液 pH 下降（50 → %.1f）" % HeroStats.value("ph"),
			HeroStats.value("ph") < 50.0)

	# 9. 敌人属性推水温：火往上、冰往下
	_shot("water_temp", 50.0)
	HeroStats.apply_element_hit(Elements.Kind.FIRE, 4.0)
	_check("火属性命中推高水温（50 → %.1f）" % HeroStats.value("water_temp"),
			HeroStats.value("water_temp") > 50.0)
	_shot("water_temp", 50.0)
	HeroStats.apply_element_hit(Elements.Kind.ICE, 4.0)
	_check("冰属性命中拉低水温（50 → %.1f）" % HeroStats.value("water_temp"),
			HeroStats.value("water_temp") < 50.0)

	# 10. Q：增压加氧 —— 含氧量上升、pH 往碱侧推、进冷却
	_shot("oxygen", 20.0)
	_shot("ph", 50.0)
	GameState.mana = GameState.max_mana
	HeroStats._decay_cd = 0.0
	var fired := HeroStats.cast_oxygenate()
	_check("Q 放得出来", fired)
	_check("Q 瞬间补氧（20 → %.1f）" % HeroStats.value("oxygen"), HeroStats.value("oxygen") > 40.0)
	_check("Q 把 pH 推向碱侧（50 → %.1f）" % HeroStats.value("ph"), HeroStats.value("ph") > 50.0)
	_check("Q 进了冷却", not HeroStats.decay_ready())
	_check("冷却中按不出第二次", not HeroStats.cast_oxygenate())

	# 10b. 2026-12-23 新氧气规则：游动补氧封顶 65；越靠海面越高（可过 65 吃气泡病）；深海不会过高
	var p := _ensure_dummy_player()
	# (a) 游动补氧封顶 65（先关掉海面补氧，单验「游动」本身）
	PlayerEffects.set_swimming(false)
	_shot("water_temp", 50.0)
	_shot("ph", 50.0)
	_shot("oxygen", 60.0)
	p.global_position = Vector3(0.0, 0.0, 0.0)
	p.velocity = Vector3(5.0, 0.0, 0.0)
	_tick(3.0)
	_check("游动补氧封顶在 65，不会自己游进气泡病（60 + 3s → %.2f）" % HeroStats.value("oxygen"),
			HeroStats.value("oxygen") <= 65.05 and HeroStats.value("oxygen") > 64.5)
	_check("封顶 65 时不报气泡病（%s）" % HeroStats.status_text(), not HeroStats.status_text().contains("气泡病"))
	PlayerEffects.set_swimming(true)
	# (b) 离海面越近含氧量越高：同样停着，靠海面比浅海深处掉得慢
	_shot("oxygen", 80.0)
	_shot("water_temp", 50.0)
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(0.0, -1.5, 0.0)
	_tick(0.5)
	var oxy_near_surface := HeroStats.value("oxygen")
	_shot("oxygen", 80.0)
	p.global_position = Vector3(0.0, -8.0, 0.0)
	_tick(0.5)
	var oxy_deeper := HeroStats.value("oxygen")
	_check("离海面越近含氧量越高（海面 y=-1.5 → %.2f；浅海深处 y=-8 → %.2f）" % [oxy_near_surface, oxy_deeper],
			oxy_near_surface > oxy_deeper + 0.3)
	# (c) 在海面附近游动能把含氧量顶过 65 → 气泡病掉血
	_shot("oxygen", 60.0)
	_shot("water_temp", 50.0)
	_shot("ph", 50.0)
	GameState.reset_run()
	var hp_b := GameState.health
	p.global_position = Vector3(0.0, -1.0, 0.0)
	p.velocity = Vector3(5.0, 0.0, 0.0)
	_tick(3.0)
	_check("在海面游动会被海面补氧顶过 65（%.1f）" % HeroStats.value("oxygen"), HeroStats.value("oxygen") > 66.0)
	_check("海面含氧过高 → 气泡病（%s）" % HeroStats.status_text(), HeroStats.status_text().contains("气泡病"))
	_check("海面气泡病掉血（%.1f → %.1f）" % [hp_b, GameState.health], GameState.health < hp_b)
	# (d) 深海不会含氧过高：过量的氧被压回 65，且深海期间不算气泡病、不掉血
	_shot("oxygen", 90.0)
	_shot("water_temp", 50.0)
	_shot("ph", 50.0)
	GameState.reset_run()
	var hp_d := GameState.health
	p.global_position = Vector3(0.0, -14.0, 0.0)
	p.velocity = Vector3.ZERO
	_tick(1.0)
	_check("深海第一秒不报气泡病、也不掉血（氧 %.1f / HP %.1f）" % [HeroStats.value("oxygen"), GameState.health],
			not HeroStats.status_text().contains("气泡病") and is_equal_approx(GameState.health, hp_d))
	_tick(4.0)
	_check("深海把过量含氧压回 65 以下（90 → %.2f）" % HeroStats.value("oxygen"),
			HeroStats.value("oxygen") <= 65.05)
	_check("深海压氧过程不掉血（HP %.1f）" % GameState.health, is_equal_approx(GameState.health, hp_d))
	# (e) 深海游动补氧也封顶 65
	_shot("oxygen", 60.0)
	p.velocity = Vector3(5.0, 0.0, 0.0)
	_tick(3.0)
	_check("深海游动补氧也封顶 65（60 + 3s → %.2f），不会过高" % HeroStats.value("oxygen"),
			HeroStats.value("oxygen") <= 65.1)
	_free_dummy_player()

	# 11. 海洋维度接的是鲨鱼娘，并且刷怪池里有喷酸怪
	Dimensions.select("ocean")
	_check("海洋维度主角改成鲨鱼娘", str(Dimensions.find("ocean").get("hero", "")) == "鲨鱼娘")
	_check("分件指向 shark", Dimensions.hero_sprite("ocean") == "shark")
	var hero := Dimensions.hero_mage("ocean")
	_check("现造出来的主角分件是 shark", hero != null and hero.rig_sprite == "shark")
	var scenes: Array = Dimensions.theme().get("scenes", [])
	_check("海洋主题挂了专属怪", scenes.size() == 1)
	var acid: Variant = load(str(scenes[0])) if scenes.size() > 0 else null
	_check("喷酸怪场景读得出来", acid is PackedScene)
	var flask: Variant = load("res://scenes/enemies/acid_flask.tscn")
	_check("酸液弹场景读得出来", flask is PackedScene)
	# 12. 进一次海洋维度：确认喷酸怪真的会跟着刷出来（关卡挂载生效）
	# 12. 重开本关的场景路由：海洋回维度关卡、森林回 main.tscn（死亡结算读它）
	Dimensions.select("ocean")
	_check("海洋：重开本关回海洋关卡", Dimensions.level_scene().ends_with("ocean_level.tscn"))
	Dimensions.select("forest")
	_check("森林：重开本关回森林关卡", Dimensions.level_scene().ends_with("forest_level.tscn"))
	Dimensions.select("ocean")

	_setup_ocean_level()


## 只给 HeroStats 读「玩家速度 / 玩家深度」用的假玩家（真 player.tscn 副作用太多）。
class DummyPlayer:
	extends CharacterBody3D
	var move_speed: float = 7.0


var _dummy_player: DummyPlayer = null


func _ensure_dummy_player() -> CharacterBody3D:
	if _dummy_player == null or not is_instance_valid(_dummy_player):
		_dummy_player = DummyPlayer.new()
		_dummy_player.add_to_group("player")
		add_child(_dummy_player)
	return _dummy_player


func _free_dummy_player() -> void:
	if _dummy_player != null and is_instance_valid(_dummy_player):
		_dummy_player.queue_free()
	_dummy_player = null
	PlayerEffects.set_swimming(false)


## 直接实例化海洋关卡（并且把刷怪间隔调快），验证：
##   1. 关卡自己会认对主角（不靠维度菜单）—— 死亡重开走的就是这条路；
##   2. 含氧量在真实帧里会变（防"tick 没被分发"）；
##   3. 刷怪池里真的有喷酸怪。
func _setup_ocean_level() -> void:
	Dimensions.select("ocean")
	# 故意先把主角换成森林法师、数值清空，验证关卡自己会认对主角
	Mage.set_loadout(0)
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


func _poll_acid() -> void:
	_acid_frames += 1
	if not _oxy_checked and _acid_frames > 90:
		# 站着不动 1.5 秒，含氧量必须真的掉下来（这条专门防"tick 没被分发"的 bug）
		var delta := HeroStats.value("oxygen") - _oxy_at_start
		_check("真实帧里含氧量会变（1.5 秒 %+.1f）" % delta, absf(delta) > 0.5)
		_oxy_checked = true
	if _acid_frames > 30:
		_check_dizzy()
		_phase = "done"
	if _phase == "done":
		print("PROBE DONE")
		get_tree().quit()


## 屏幕扭曲层测试：能被实例化、缺氧时可见、强度真的喂进 shader。
## （shader 编译失败会在日志里报 ERROR，所以"能跑到这里"也说明它编译过了。）
func _check_dizzy() -> void:
	var dizzy := DizzyOverlay.new()
	add_child(dizzy)
	dizzy.amount = 0.8
	dizzy._process(0.016)
	_check("扭曲层缺氧时可见", dizzy._rect.visible)
	_check("扭曲层把强度喂进了 shader（%.2f）"
			% float(dizzy._mat.get_shader_parameter("amount")),
			float(dizzy._mat.get_shader_parameter("amount")) > 0.5)
	_check("扭曲层用的是 screen_texture shader", dizzy._mat.shader != null)
	dizzy.amount = 0.0
	dizzy._process(0.016)
	_check("不缺氧时扭曲层收起来", not dizzy._rect.visible)
	dizzy.queue_free()


## 关卡 _ready 跑完后再确认主角认对了（等几帧，别在场景换好之前就看）。
func _enter_hero_phase() -> void:
	_hero_frames += 1
	if _hero_frames < 5:
		return
	_check("进海洋关卡后 HeroStats 自己认对主角", HeroStats.hero_id == "shark")
	_check("进海洋关卡后 Mage 换成鲨鱼娘",
			Mage.primary != null and Mage.primary.rig_sprite == "shark")
	_oxy_at_start = HeroStats.value("oxygen")
	# 13. 刷怪池里真的挂了喷酸怪：**固定随机种子**后直接驱动刷怪，
	#     不靠墙钟等"哪次随机抽到它"（那样会偶发失败，不封闭）。
	seed(20261130)
	var lvl: Node = get_tree().current_scene.get_node("Level")
	var enemies: Node3D = lvl.get_node("Enemies")
	var acid_spawns := 0
	for i in 60:
		var before := enemies.get_child_count()
		lvl._spawn()
		if enemies.get_child_count() > before:
			var spawned: Node3D = enemies.get_child(enemies.get_child_count() - 1)
			if str(spawned.scene_file_path).contains("acid_spitter"):
				acid_spawns += 1
	_check("刷怪池会刷出喷酸怪（60 次里 %d 只）" % acid_spawns, acid_spawns > 0)
	_phase = "acid"
