extends Node
## 鸟人（天空）自检：三条数值 + 高度风险/收益 + 翼力扇翅/滑翔 + 气流 + Q 俯冲 + 关卡集成。

const EPS := 0.02
const LEVEL := "res://scenes/world/dimension_level.tscn"

class DummyPlayer extends CharacterBody3D:
	var move_speed: float = 7.0

var frames := 0
var _probe: DummyPlayer
var _phase := ""
var _probe_frames := 0
var _alt_at_start := -1.0
var _alt_checked := false
var _q_started := false
var _q_done := false
var _rig_check_at := -1
var _rig_checked := false
var _hero_frames := 0


func _ready() -> void:
	_setup.call_deferred()


func _setup() -> void:
	HeroStats.setup("bird")
	_probe = DummyPlayer.new()
	_probe.add_to_group("player")
	_probe.velocity = Vector3.ZERO
	add_child(_probe)


func _check(label: String, ok: bool) -> void:
	print("TEST %s  %s" % ["PASS" if ok else "FAIL", label])


func _tick(seconds: float) -> void:
	for _i in int(seconds * 60.0):
		HeroStats._tick_bird(1.0 / 60.0)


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
	HeroStats.setup("bird")
	_probe.velocity = Vector3.ZERO
	# 1. 三条数值与开局
	_check("三条专属数值建好了", HeroStats.stats.size() == 3)
	_check("翼力开局 50", is_equal_approx(HeroStats.value("wing"), 50.0))
	_check("高度开局 50", is_equal_approx(HeroStats.value("altitude"), 50.0))
	_check("气流开局 50", is_equal_approx(HeroStats.value("airflow"), 50.0))

	# 2. 翼力：滑翔回、扇翅掉、出手掉
	_shot("wing", 50.0)
	_probe.velocity = Vector3.ZERO
	_tick(1.0)
	_check("滑翔回翼力（1 秒后 %.1f > 50）" % HeroStats.value("wing"),
			HeroStats.value("wing") > 50.0)
	_shot("wing", 50.0)
	_probe.velocity = Vector3(7.0, 0.0, 0.0)
	_tick(1.0)
	_check("全速扇翅掉翼力（1 秒后 %.1f < 50）" % HeroStats.value("wing"),
			HeroStats.value("wing") < 50.0)
	var w0 := HeroStats.value("wing")
	HeroStats.note_attack()
	_check("每次出手也掉翼力（%.1f → %.1f）" % [w0, HeroStats.value("wing")],
			HeroStats.value("wing") < w0)

	# 3. 翼力不足 → 移速/攻速下降
	_shot("wing", 10.0)
	_check("翼力不足降移速（×%.2f）" % HeroStats.move_scale(), HeroStats.move_scale() < 0.9)
	_check("翼力不足降攻速（×%.2f）" % HeroStats.attack_scale(), HeroStats.attack_scale() < 0.9)
	_check("状态里报了翼力不足", HeroStats.status_text().contains("翼力不足"))

	# 4. 翼力耗尽（全速飞行时）→ 坠落
	_shot("wing", 0.1)
	_probe.velocity = Vector3(7.0, 0.0, 0.0)
	_tick(1.0)
	_check("翼力耗尽会坠落", HeroStats._fallen)
	_check("坠落时交不出手", not HeroStats.can_attack())
	_check("状态里报了坠落", HeroStats.status_text().contains("坠落"))
	_probe.velocity = Vector3.ZERO
	_tick(3.0)
	_check("坠落结束后恢复（翼力 %.1f）" % HeroStats.value("wing"),
			not HeroStats._fallen and HeroStats.value("wing") > 20.0)
	_check("恢复后能攻击", HeroStats.can_attack())

	# 5. 高度：站着下沉、扇翅抬升
	_shot("wing", 50.0)
	_shot("altitude", 50.0)
	_shot("airflow", 50.0)
	_probe.velocity = Vector3.ZERO
	_tick(1.0)
	_check("站着不动高度下沉（1 秒后 %.1f < 50）" % HeroStats.value("altitude"),
			HeroStats.value("altitude") < 50.0)
	_shot("altitude", 50.0)
	_probe.velocity = Vector3(7.0, 0.0, 0.0)
	_tick(1.0)
	_check("扇翅把高度抬起来（1 秒后 %.1f > 50）" % HeroStats.value("altitude"),
			HeroStats.value("altitude") > 50.0)

	# 6. 高度 = 安全 ↔ 输出
	_shot("wing", 50.0)
	_shot("altitude", 100.0)
	_check("高空减伤（挨打 ×%.2f）" % HeroStats.damage_taken_scale(),
			absf(HeroStats.damage_taken_scale() - 0.55) < EPS)
	_check("高空攻速下降（×%.2f）" % HeroStats.attack_scale(),
			absf(HeroStats.attack_scale() - 0.75) < EPS)
	_check("高空输出下降（×%.2f）" % HeroStats.damage_scale(),
			absf(HeroStats.damage_scale() - 0.70) < EPS)
	_check("状态里报了高空", HeroStats.status_text().contains("高空"))
	_shot("altitude", 0.0)
	_check("低空挨打更疼（挨打 ×%.2f）" % HeroStats.damage_taken_scale(),
			absf(HeroStats.damage_taken_scale() - 1.20) < EPS)
	_check("低空攻速提升（×%.2f）" % HeroStats.attack_scale(),
			absf(HeroStats.attack_scale() - 1.30) < EPS)
	_check("低空输出提升（×%.2f）" % HeroStats.damage_scale(),
			absf(HeroStats.damage_scale() - 1.40) < EPS)
	_check("状态里报了低空", HeroStats.status_text().contains("低空"))

	# 7. 气流：下沉气流让高度掉更快、上升气流托住
	_probe.velocity = Vector3.ZERO
	_shot("altitude", 50.0)
	_shot("airflow", 10.0)
	_tick(1.0)
	var d_low := HeroStats.value("altitude") - 50.0
	_shot("altitude", 50.0)
	_shot("airflow", 90.0)
	_tick(1.0)
	var d_high := HeroStats.value("altitude") - 50.0
	_check("下沉气流让高度掉更快（低 %+.1f / 高 %+.1f）" % [d_low, d_high], d_low < d_high - 0.5)
	_shot("airflow", 50.0)
	HeroStats.apply_element_hit(Elements.Kind.WIND, 4.0)
	_check("风属性把气流往上托（50 → %.1f）" % HeroStats.value("airflow"),
			HeroStats.value("airflow") > 50.0)
	_shot("airflow", 50.0)
	HeroStats.apply_element_hit(Elements.Kind.ARCANE, 4.0)
	_check("秘法把气流往下压（50 → %.1f）" % HeroStats.value("airflow"),
			HeroStats.value("airflow") < 50.0)

	# 8. Q 俯冲
	GameState.mana = GameState.max_mana
	HeroStats._decay_cd = 0.0
	_shot("wing", 50.0)
	_shot("altitude", 80.0)
	var fired := HeroStats.cast_dive()
	_check("Q 放得出来", fired)
	_check("Q 把高度压下去（80 → %.1f）" % HeroStats.value("altitude"),
			HeroStats.value("altitude") < 60.0)
	_check("Q 花掉翼力（→ %.1f）" % HeroStats.value("wing"), HeroStats.value("wing") < 40.0)
	_check("Q 进了冷却", not HeroStats.skill_ready())
	_check("冷却中按不出第二次", not HeroStats.cast_dive())
	_check("俯冲期间攻速加成（×%.2f）" % HeroStats.attack_scale(),
			HeroStats.attack_scale() > 1.2)
	_check("俯冲期间伤害加成（×%.2f）" % HeroStats.damage_scale(),
			HeroStats.damage_scale() > 1.1)
	_check("状态里报了俯冲", HeroStats.status_text().contains("俯冲"))
	HeroStats._decay_cd = 0.0
	HeroStats._dive_left = 0.0
	_shot("wing", 5.0)
	_check("翼力不够放不出 Q", not HeroStats.cast_dive())

	# 9. 弹体的视觉高度：碰撞留在地面，贴图抬到手上
	var bolt: Node = load("res://scenes/spells/magic_bolt.tscn").instantiate()
	add_child(bolt)
	bolt.set_visual_height(2.5)
	var bs := bolt.get_node("Sprite") as Sprite3D
	_check("弹体贴图能单独抬高（y=%.1f）" % bs.position.y, absf(bs.position.y - 2.5) < 0.01)
	bolt.queue_free()

	# 10. 维度 + 地下城已删除
	Dimensions.select("sky")
	_check("天空维度主角改成鸟人", str(Dimensions.find("sky").get("hero", "")) == "鸟人")
	_check("分件指向 bird", Dimensions.hero_sprite("sky") == "bird")
	var hero := Dimensions.hero_mage("sky")
	_check("现造出来的主角分件是 bird", hero != null and hero.rig_sprite == "bird")
	var kinds: Array = Dimensions.theme().get("enemies", [])
	_check("天空刷怪池里有风 + 秘法", kinds.has(Elements.Kind.WIND)
			and kinds.has(Elements.Kind.ARCANE))
	_check("天空：重开本关回维度关卡", Dimensions.level_scene().ends_with("dimension_level.tscn"))
	_check("地下城维度已删除", Dimensions.find("dungeon").is_empty())
	_check("现在一共 8 个维度", Dimensions.ALL.size() == 8)

	_setup_sky_level()


## 实例化真实的天空关卡（刷怪调快），验证：
##   1. 关卡自己认对主角；2. 高度在真实帧里会变；3. Q 真打得到；4. 高度真的抬起了分件。
func _setup_sky_level() -> void:
	if is_instance_valid(_probe):
		_probe.remove_from_group("player")
		_probe.queue_free()
	Dimensions.select("sky")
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
	_check("进天空关卡后 HeroStats 自己认对主角", HeroStats.hero_id == "bird")
	_check("进天空关卡后 Mage 换成鸟人",
			Mage.primary != null and Mage.primary.rig_sprite == "bird")
	_alt_at_start = HeroStats.value("altitude")
	_phase = "probe"


func _poll() -> void:
	_probe_frames += 1
	if not _alt_checked and _probe_frames > 90:
		var delta := HeroStats.value("altitude") - _alt_at_start
		_check("真实帧里高度会变（1.5 秒 %+.1f）" % delta, delta < -0.3)
		_alt_checked = true
	if not _q_started and _probe_frames > 100:
		_do_q_probe()
	if _q_done and not _rig_checked and _probe_frames >= _rig_check_at:
		_check_rig()
	if _rig_checked and _probe_frames > _rig_check_at + 5:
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
	HeroStats.stats["wing"] = 50.0
	HeroStats.stats["altitude"] = 85.0
	HeroStats._decay_cd = 0.0
	GameState.mana = GameState.max_mana
	_q_started = true
	var alt_before := HeroStats.value("altitude")
	var fired := HeroStats.cast_dive()
	_check("真实场景里 Q 放得出来", fired)
	_check("Q 在真实场景里打到了敌人（%.0f → %.0f）" % [hp0, slime.health],
			slime.health < hp0)
	_check("Q 在真实场景里压低了高度（%.1f → %.1f）" % [alt_before, HeroStats.value("altitude")],
			HeroStats.value("altitude") < alt_before)
	_check("Q 在真实场景里进入俯冲", HeroStats._dive_left > 0.0)
	# 高度视觉：把高度顶到 100，几帧后分件应该被抬起来（下一帧再查）
	HeroStats.stats["altitude"] = 100.0
	_q_done = true
	_rig_check_at = _probe_frames + 3


## 高度视觉：分件整体抬高，影子留在地上。
func _check_rig() -> void:
	_rig_checked = true
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		_check("高度把分件抬起来了", false)
		return
	var rig := player.get_node_or_null("Rig") as Node3D
	_check("高度把分件真的抬离地面（y=%.2f > 2.5）"
			% (rig.position.y if rig != null else -1.0), irg_ok(rig))
	var shadow := player.get_node_or_null("Shadow") as MeshInstance3D
	var mat: StandardMaterial3D = null
	if shadow != null:
		mat = shadow.material_override as StandardMaterial3D
	_check("影子随高度缩小（scale=%.2f）" % (shadow.scale.x if shadow != null else -1.0),
			shadow != null and shadow.scale.x < 0.7)
	_check("影子随高度变淡但还看得见（alpha=%.2f）" % (mat.albedo_color.a if mat != null else -1.0),
			mat != null and mat.albedo_color.a < 0.8 and mat.albedo_color.a > 0.4)


func irg_ok(rig: Node3D) -> bool:
	return rig != null and rig.position.y > 2.5
