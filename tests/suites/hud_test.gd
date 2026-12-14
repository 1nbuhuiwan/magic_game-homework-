extends Node
## 通过实际 HUD 读取标签和进度，不依赖私有数据或截图。

var _fails := 0
var hud: CanvasLayer


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	Dimensions.select("forest")
	HeroStats.setup("")
	GameState.reset_all()
	Mage.set_loadout(0)
	Survival.reset()
	Survival.active = false
	hud = preload("res://scenes/ui/hud.tscn").instantiate()
	add_child(hud)
	await _settle()
	var heat := _control("Dial_temperature")
	var wet := _control("Dial_humidity")
	var mind := _control("Dial_sanity")
	_check(heat.visible and wet.visible and mind.visible and heat.position.y > 675,
			"森林三表盘在左下")
	_check(heat.get_rect().end.x <= wet.position.x and wet.get_rect().end.x <= mind.position.x
			and mind.get_rect().end.y < 900, "表盘横向不重叠且底部留白")
	_check(heat.get_node("Value").text == "50" and heat.get_node("Caption").text == "温度",
			"初始显示温度和数值")
	var limit := Survival.temperature().upper_bound()
	Survival.from_dict({"temperature": limit, "humidity": 0, "sanity": 100})
	await _settle()
	_check(heat.get_node("Caption").text == "温度", "刚好在上界仍为安全")
	_check(wet.get_node("Caption").text == "过干" and mind.get_node("Caption").text == "狂热",
			"湿度偏低和精神偏高分别提示")
	_check(mind.get_node("Value").text == "100" and wet.get_node("Value").text == "0",
			"两端读数完整")
	Survival.from_dict({"temperature": limit + 1, "humidity": 100, "sanity": 0})
	await _settle()
	_check(heat.get_node("Caption").text == "过热" and wet.get_node("Caption").text == "过湿"
			and mind.get_node("Caption").text == "崩溃", "越界铭牌切换为具体状态")
	GameState.add_xp(10)
	await _settle()
	_check(heat.get_node("Caption").text == "温度", "升级拓宽耐受后铭牌恢复")
	Survival.from_dict({"temperature": 0})
	await _settle()
	_check(heat.get_node("Caption").text == "失温", "低温警告")
	GameState.damage_player(23)
	GameState.spend_mana(14)
	_check(_control("Health").position.y < 100 and _control("Health").get_node("Readout").text == "77 / 100",
			"生命移至左上并响应受伤")
	_check(_control("Mana").get_node("Readout").text == "36 / 50", "法力显示消耗")
	Skills.activate(Skills.HERO)
	await _settle()
	_check(_control("Key2").text == "I" and int(_control("Cooldown2").text) > 0,
			"冷却期间保留技能按键")
	_check(not _control("Books").visible, "空装备栏不遮挡战场")
	var ids := SpellBook.book_ids()
	SpellBook.equip(0, ids[0])
	SpellBook.equip(2, ids[1])
	SpellBook.rotate_active()
	_check(_control("Books").visible and _control("Current").text == SpellBook.books[ids[1]]["name"],
			"魔法书切换跳过空位并显示书名")
	HeroStats.setup("skeleton")
	await _settle()
	_check(not heat.visible and _control("Dial_bone_age").get_node("Value").text == "20",
			"切换维度后显示专属表盘")
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()


func _control(id: String) -> Control:
	return hud.find_child(id, true, false) as Control


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
