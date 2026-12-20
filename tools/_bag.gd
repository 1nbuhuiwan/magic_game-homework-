extends Node
## 背包与武器附魔示范截图（在真实小镇场景里打开界面）。
## 输出：user://bag_case.png、user://weapon_enchant.png（走 tests/support/screenshot.gd）。

const Shot := preload("res://tests/support/screenshot.gd")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var node: Node = load("res://scenes/town/town.tscn").instantiate()
	get_tree().root.add_child(node)
	get_tree().current_scene = node
	await _wait(24)

	SpellBook.reset()
	# 魔法书 / 普通卷轴占满 6 格；当前书 = 陨星坠落（摊开态）。
	SpellBook.equip(0, "spark")
	SpellBook.equip(1, "frost_spike")
	SpellBook.equip(2, "meteor")
	SpellBook.equip(3, "haste")
	SpellBook.equip(4, "flame_nova")
	SpellBook.equip_scroll("flame_cloak")
	SpellBook.active_slot = 2
	# 示范状态：法杖已附 2 张祝福卷轴；卷轴库仍保留每种至少 1 张（14 种都可见）。
	SpellBook.set_blessed("chain_lightning", true)
	SpellBook.scroll_bag["vitality"] = 2
	SpellBook.scroll_bag["focus"] = 2
	SpellBook.attach_scroll("vitality", 0)
	SpellBook.attach_scroll("focus", 1)
	await _wait(4)

	var book_ui := get_tree().current_scene.get_node("BookUI")
	print("[背包] 书库 %d 本，卷轴库 %d 种，已装 %d/%d，法杖已附 %s"
			% [SpellBook.book_ids().size(), SpellBook.scroll_ids().size(),
				SpellBook.equipped.filter(func(id: String) -> bool: return id != "").size(),
				SpellBook.MAX_EQUIP, str(SpellBook.weapon_scrolls)])
	print("       当前书 = %s，生命加成（含杖上卷轴）= %.2f"
			% [SpellBook.active_id(), SpellBook.bonus("health")])

	book_ui.open()
	await _wait(3)
	var bag_path := "user://bag_case.png"
	var bag_ok: bool = Shot.shot(self, bag_path)
	print("[截图] %s %s" % [bag_path,
			"→ " + ProjectSettings.globalize_path(bag_path) if bag_ok else "（无渲染模式，未输出）"])

	# 附魔示范：14 种卷轴全部祝过福（先卸下出战栏里的普通卷轴，避免祝福卷轴占出战栏）。
	var cloak_slot := SpellBook.equipped.find("flame_cloak")
	if cloak_slot >= 0:
		SpellBook.unequip(cloak_slot)
	for id in SpellBook.all_scroll_ids():
		if not SpellBook.is_blessed(id):
			SpellBook.set_blessed(id, true)
	book_ui.open_enchant()
	await _wait(3)
	print("[附魔] 法杖已附 %s，可附魔祝福卷轴 %d 种"
			% [str(SpellBook.weapon_scrolls), SpellBook.blessed_ids().size()])
	var ench_path := "user://weapon_enchant.png"
	var ench_ok: bool = Shot.shot(self, ench_path)
	print("[截图] %s %s" % [ench_path,
			"→ " + ProjectSettings.globalize_path(ench_path) if ench_ok else "（无渲染模式，未输出）"])

	get_tree().quit()


func _wait(frames: int) -> void:
	for _i in frames:
		await get_tree().process_frame
