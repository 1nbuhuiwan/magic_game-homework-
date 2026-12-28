extends Node
## 战斗回归：2026-12-02 审查的 S1/S2/S3/S4 四组 bug。
##
##   S1 尸体还能打人        → 死了立刻退组 + 关碰撞 + 停逻辑
##   S2 尸体重复计近战击杀   → 扫击跳过尸体，只在"这一刀打死"时记一次
##   S3 领域减速永久改速度   → 改走 apply_slow（限时、会恢复）
##   S4 处决取消钩子失效     → 哥布林/魔兽/BOSS 都要真的取消蓄力
##
## 真关卡 + 真帧（受击、蓄力、减速都要跑 _physics_process 才可信）。

const LEVEL := "res://scenes/world/dimension_level.tscn"
const SLIME := "res://scenes/enemies/slime.tscn"
const GOBLIN := "res://scenes/enemies/goblin.tscn"
const BEAST := "res://scenes/enemies/beast.tscn"
const BOSS := "res://scenes/enemies/boss_bear.tscn"

var _fails := 0
var _player: Node3D
var _caster: Node


func _ready() -> void:
	_setup.call_deferred()


func _setup() -> void:
	Dimensions.select("desert")
	Mage.set_hero(Dimensions.hero_mage("desert"))
	HeroStats.setup("skeleton")
	GameState.reset_all()
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	get_tree().change_scene_to_file(LEVEL)
	await get_tree().create_timer(0.5).timeout
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_check(_player != null, "沙漠关卡里拿到玩家")
	if _player == null:
		_finish()
		return
	_caster = _player.get_node("SpellCaster")
	await _clear_enemies()

	await _s1_corpse_cannot_attack()
	await _s2_corpse_not_counted_as_kill()
	await _s3_slow_field_is_temporary()
	await _s4_cancel_windup()
	_finish()


## S1：打死一只贴着玩家的怪，它不能再动手。
func _s1_corpse_cannot_attack() -> void:
	GameState.health = 100.0
	var e: Node3D = _spawn(SLIME, _player.global_position + Vector3(0.8, 0, 0), {
		"contact_damage": 30.0, "attack_interval": 0.02, "attack_windup": 0.02,
	})
	e.take_damage(9999.0)
	_check(e.has_method("is_dead") and e.is_dead(), "S1 打死之后 is_dead() 为真")
	_check(not e.is_in_group("enemy"), "S1 尸体立刻退出 enemy 组（不再被瞄准/结算）")
	var hp_before := GameState.health
	await _wait_frames(45)
	_check(is_equal_approx(GameState.health, hp_before),
			"S1 贴着尸体的 0.75 秒里一滴血没掉（%.0f）" % (hp_before - GameState.health))
	_check(not is_instance_valid(e) or (e.is_dead() and not e.is_in_group("enemy")),
			"S1 尸体没有复活/回组")


## S2：对着尸体挥刀，不能再算一次近战击杀（骨龄不该被反复回退）。
func _s2_corpse_not_counted_as_kill() -> void:
	await _clear_enemies()
	HeroStats.setup("skeleton")
	HeroStats.add("bone_age", 50.0 - HeroStats.value("bone_age"))
	var e: Node3D = _spawn(SLIME, _player.global_position + Vector3(2.0, 0, 0), {})
	e.take_damage(9999.0)
	await _wait_frames(3)
	var age_before: float = HeroStats.value("bone_age")
	var hits: int = _caster.melee_sweep(Vector3(1, 0, 0))
	_check(hits == 0, "S2 扫击跳过尸体（命中 %d）" % hits)
	_check(is_equal_approx(HeroStats.value("bone_age"), age_before),
			"S2 对着尸体挥刀不回退骨龄（%.1f → %.1f）" % [age_before, HeroStats.value("bone_age")])


## S3：SLOW_FIELD 只做"限时减速"，不能永久改掉 move_speed。
func _s3_slow_field_is_temporary() -> void:
	await _clear_enemies()
	var e: Node3D = _spawn(SLIME, _player.global_position + Vector3(2.0, 0, 0), {
		"move_speed": 4.0,
		"health": 99999.0,   # 别被玩家的自动攻击顺手打死（尸体不 tick 减速）
	})
	var base_speed: float = float(e.get("move_speed"))
	SpellBook._slow_around(4.0, 0.45)
	_check(e.has_method("is_slowed") and e.is_slowed(), "S3 领域内的怪被减速")
	_check(is_equal_approx(float(e.get("move_speed")), base_speed),
			"S3 move_speed 本体没被改写（%.1f）" % float(e.get("move_speed")))
	await _wait_frames(40)  # 0.66s > SLOW_FIELD_HOLD(0.35s)
	_check(not e.is_slowed(), "S3 离开领域后减速自动结束")
	_check(is_equal_approx(float(e.get("slow_scale")), 1.0),
			"S3 减速系数恢复到 1.0（%.2f）" % float(e.get("slow_scale")))


## S4：处决的 cancel_windup 必须真的打断各子类的蓄力。
func _s4_cancel_windup() -> void:
	await _clear_enemies()
	var goblin: Node3D = _spawn(GOBLIN, _player.global_position + Vector3(6, 0, 0), {})
	goblin.set("_throw_windup", 0.5)
	_check(goblin.is_winding_up(), "S4 哥布林投掷蓄力中")
	goblin.cancel_windup()
	_check(not goblin.is_winding_up(), "S4 处决打断哥布林的投掷（下一帧不会扔石头）")

	var beast: Node3D = _spawn(BEAST, _player.global_position + Vector3(7, 0, 0), {})
	beast._enter(1, 0.6)  # State.WINDUP
	_check(beast.is_winding_up(), "S4 魔兽蓄力中")
	beast.cancel_windup()
	_check(not beast.is_winding_up(), "S4 处决打断魔兽的蓄力（不会照原方向冲撞）")

	var boss: Node3D = _spawn(BOSS, _player.global_position + Vector3(9, 0, 0), {})
	boss.set("_winding_up", 0.5)
	boss._enter(1, 0.6, 0)  # State.SLAM_RISE
	_check(boss.is_winding_up(), "S4 BOSS 起跳蓄力中")
	boss.cancel_windup()
	_check(not boss.is_winding_up(), "S4 处决打断 BOSS 的起跳")
	_check(is_zero_approx(float(boss.get("_winding_up"))),
			"S4 处决同时清掉 BOSS 的基类蓄力（%.2f）" % float(boss.get("_winding_up")))


# ── 工具 ────────────────────────────────────────────────────────────────


func _spawn(scene: String, at: Vector3, props: Dictionary) -> Node3D:
	var e: Node3D = load(scene).instantiate()
	get_tree().current_scene.add_child(e)
	e.global_position = at
	for k in props:
		e.set(k, props[k])
	if not props.has("move_speed"):
		e.set("move_speed", 0.0)
	return e


func _clear_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		e.queue_free()
	await _wait_frames(3)


func _wait_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1


func _finish() -> void:
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()
