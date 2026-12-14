extends Node3D
## 在物理帧里观察命中、退开、经验到账。固定地面为零重力，避免碰撞干扰。

const BEAST := preload("res://scenes/enemies/beast.tscn")
var _fails := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	GameState.reset_all()
	var player := Node3D.new()
	add_child(player)
	player.add_to_group("player")
	var mob := BEAST.instantiate() as EnemyBase
	mob.gravity = 0.0
	mob.knockback_resistance = 0.5
	mob.position = Vector3(10, 0, 0)
	add_child(mob)
	await get_tree().physics_frame
	mob.take_damage(1.0, Vector3.RIGHT)
	await _frames(2)
	_check(is_equal_approx(mob.position.x, 10.0), "命中后短暂停顿")
	await _frames(6)
	_check(mob.position.x > 10.15, "追击时被打退，AI 不会覆盖击退")
	await _frames(18)
	_check(mob.velocity.x < 0, "受击后恢复追击")
	mob.knockback_resistance = 1.0
	var x := mob.position.x
	mob.take_damage(1.0, Vector3.RIGHT)
	await _frames(4)
	_check(mob.position.x < x, "完全抗击退的单位不被定住")
	mob.take_damage(9999.0)
	mob.take_damage(9999.0)
	await _frames(15)
	_check(GameState.kills == 1 and GameState.level == 1 and GameState.xp == 0,
			"远处击杀只记一次，尚未收到经验")
	var drops := get_tree().get_nodes_in_group("xp_orb")
	_check(drops.size() == 1, "同一敌人只掉一颗经验球")
	if drops.size() == 1:
		var orb := drops[0] as Node3D
		player.position = orb.position - Vector3.RIGHT * 3.5
		var start := orb.position.x
		await _frames(5)
		_check(is_instance_valid(orb) and orb.position.x < start, "靠近后吸附，经验球飞向玩家")
		await _frames(35)
		_check(not is_instance_valid(orb) and GameState.level == 2 and GameState.xp == 0,
				"魔兽的 10 点经验恰好升到二级，拾取后回收")
	var boss := BEAST.instantiate() as EnemyBase
	boss.add_to_group("boss")
	add_child(boss)
	boss.take_damage(9999.0)
	_check(GameState.level == 2 and GameState.xp == 10 and not get_tree().has_group("xp_orb"),
			"首领奖励在切场景前直接到账")
	await _frames(46)
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
