extends Node
## 拍背包（皮箱）
var frames := 0
func _ready() -> void: _setup.call_deferred()
func _setup() -> void:
	var node: Node = load("res://scenes/town/town.tscn").instantiate()
	get_tree().root.add_child(node); get_tree().current_scene = node

func _process(_d: float) -> void:
	frames += 1
	if frames == 30:
		SpellBook.equip(0, "spark")
		SpellBook.equip(1, "frost_spike")
		SpellBook.equip(2, "meteor")
		SpellBook.equip(3, "haste")
		SpellBook.equip_scroll("flame_cloak")   # 装备栏里也放一张普通卷轴（按 K 放）
		SpellBook.active_slot = 2
		SpellBook.changed.emit()
		SpellBook.attach_scroll("vitality", 0)
		SpellBook.attach_scroll("focus", 1)
		print("[背包] 书库 %d 本，卷轴库 %d 种，法杖插了 %s"
			% [SpellBook.book_ids().size(), SpellBook.scroll_ids().size(),
				str(SpellBook.weapon_scrolls)])
		print("       生命加成（含杖上卷轴）=%.2f" % SpellBook.bonus("health"))
		get_tree().current_scene.get_node("BookUI").open()
		await get_tree().process_frame
		var bu = get_tree().current_scene.get_node("BookUI")
		var b = bu._canvas.get_child(1)
		print("[诊断] 装备格 size=%s  最小=%s  子节点=%s" % [str(b.size), str(b.get_combined_minimum_size()), str(b.get_child(0).size)])
		var lib = bu._canvas.get_child(7)
		print("[诊断] 书库格 size=%s" % str(lib.size))
	elif frames == 90:
		get_viewport().get_texture().get_image().save_png("res://docs/screenshots/bag_case.png")
		print("[截图] bag_case.png")
		get_tree().quit()
