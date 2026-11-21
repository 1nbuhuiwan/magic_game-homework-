extends Node
## 新森林 + K/J 冒烟测试：K 普攻无元素不推数值，J 元素攻击推数值。
var _fails := 0
var _shot := ""

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	_check(_first_key("switch_guardian") == KEY_TAB, "TAB 切换加护")
	Mage.acquire(1)
	Mage.cycle_active()
	_check(Mage.active_index == 1, "TAB 循环到第二个加护")
	_check(_first_key("skill_priest") == KEY_N, "恢复法术在 N")
	_check(_first_key("skill_warrior") == KEY_M, "力量法术在 M")
	_check(_first_key("skill_hero") == KEY_I, "原 V 技能在 I")
	Mage.set_loadout(0)
	Dimensions.select("forest")
	HeroStats.setup("")
	GameState.reset_all()
	var forest: Node3D = load("res://scenes/forest/forest_level.tscn").instantiate() as Node3D
	add_child(forest)
	await get_tree().create_timer(0.5).timeout

	var player := get_tree().get_first_node_in_group("player")
	_check(player != null, "新森林生成玩家")
	if player != null:
		var rig = player.get_node("Rig")
		rig.set_motion(1.0, true)
		_check(rig._sprite.flip_h == true, "向左移动时翻转朝左")
		rig.set_motion(1.0, false)
		_check(rig._sprite.flip_h == false, "向右移动时不翻成朝左")
	var caster = player.get_node("SpellCaster") if player != null else null
	_check(caster != null, "玩家有 SpellCaster")
	var proj := get_tree().get_first_node_in_group("projectile_container")
	_check(proj != null, "新森林有弹体容器")
	var temp0: float = Survival.get_stat("temperature").value
	var count0: int = proj.get_child_count() if proj != null else 0
	caster._forest_attack(load("res://resources/spells/basic_bolt.tres"), false, true)
	await get_tree().physics_frame
	_check(proj.get_child_count() > count0, "K 普攻生成弹体")
	_check(is_equal_approx(Survival.get_stat("temperature").value, temp0), "K 普攻不推温度")

	var temp1: float = Survival.get_stat("temperature").value
	var count1: int = proj.get_child_count()
	caster._forest_attack(Mage.primary_spell(), true, false)
	await get_tree().physics_frame
	_check(proj.get_child_count() > count1, "J 元素攻击生成弹体")
	_check(not is_equal_approx(Survival.get_stat("temperature").value, temp1), "J 元素攻击推温度")

	var casts0: int = caster.basic_casts
	Input.action_press("scroll_cast")
	await get_tree().create_timer(1.4).timeout
	Input.action_release("scroll_cast")
	await get_tree().physics_frame
	_check(caster.basic_casts - casts0 >= 2, "K 长按自动普攻至少 2 次")

	var ecasts0: int = caster.elemental_casts
	Input.action_press("elemental_attack")
	await get_tree().create_timer(1.4).timeout
	Input.action_release("elemental_attack")
	await get_tree().physics_frame
	_check(caster.elemental_casts - ecasts0 >= 2, "J 长按自动元素攻击至少 2 次")

	_shot = ProjectSettings.globalize_path("user://forest_new.png")
	get_viewport().get_texture().get_image().save_png(_shot)
	print("SHOT " + _shot)
	# 死亡流程复现：血量归零后应该暂停、弹出死亡面板，并且能解除暂停。
	GameState.health = 1.0
	GameState.damage_player(9999.0)
	await get_tree().process_frame
	print("DEATH paused=" + str(get_tree().paused) + " dead=" + str(GameState.dead))
	var death_screen = forest.get_node_or_null("DeathScreen")
	print("DEATH screen=" + str(death_screen != null) + " visible=" + str(death_screen._root.visible if death_screen != null else false))
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()

func _first_key(action: String) -> int:
	var events := InputMap.action_get_events(action)
	return int(events[0].physical_keycode) if not events.is_empty() else 0


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
