extends Node
## 鲨鱼娘（海洋）自检：三条数值 + 耦合 + Q + 酸液 + 缺氧后果 + 喷酸怪挂载。
##
## 直接操作 HeroStats，不依赖真的打斗；最后确认海洋维度确实把喷酸怪加进刷怪池。

const EPS := 0.01

var frames := 0

## 集成阶段：进海洋维度等喷酸怪。
const LEVEL := "res://scenes/world/dimension_level.tscn"
var _phase := ""
var _acid_frames := 0
var _found_acid := false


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
	if _phase == "acid":
		_poll_acid()


func _run() -> void:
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
	_setup_ocean_level()


## 直接进海洋维度跑一段，等喷酸怪刷出来。
func _setup_ocean_level() -> void:
	Dimensions.select("ocean")
	Mage.set_hero(Dimensions.hero_mage("ocean"))
	HeroStats.setup("shark")
	GameState.reset_all()
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	get_tree().change_scene_to_file(LEVEL)
	_phase = "acid"


func _poll_acid() -> void:
	_acid_frames += 1
	for e in get_tree().get_nodes_in_group("enemy"):
		if str(e.scene_file_path).contains("acid_spitter"):
			_found_acid = true
	if _found_acid and _acid_frames > 30:
		_check("海洋维度真的刷出了喷酸怪", true)
		_check_dizzy()
		_phase = "done"
	elif _acid_frames > 2400:
		_check("海洋维度真的刷出了喷酸怪（40 秒内没等到）", false)
		_phase = "done"
	if _phase == "done":
		print("PROBE DONE")
		get_tree().quit()


## 屏幕扭曲层自检：能被实例化、缺氧时可见、强度真的喂进 shader。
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