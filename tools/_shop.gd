extends Node
## 临时自检：魔法铺 + 武器附魔二级菜单。跑完打结果、拍两张图。
var frames := 0
var _bu: Node
var _shop: Node

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	var node: Node = load("res://scenes/town/town.tscn").instantiate()
	get_tree().root.add_child(node)
	get_tree().current_scene = node

func _check(label: String, ok: bool) -> void:
	print("TEST %s  %s" % ["PASS" if ok else "FAIL", label])

func _process(_d: float) -> void:
	frames += 1
	if frames == 30:
		_shop = get_tree().get_first_node_in_group("magic_shop")
		_check("镇里有魔法铺界面", _shop != null)
		var keeper := get_tree().current_scene.get_node("Props/ShopKeeper/InteractionArea")
		_check("店主的提示语 = %s" % keeper.get_prompt(), keeper.get_prompt() != "")
		keeper.interact()                      # 相当于玩家按 F
		_check("按 F 打开了魔法铺", _shop.is_modal_open())
	elif frames == 45:
		get_viewport().get_texture().get_image().save_png("res://docs/magic_shop.png")
		print("[截图] docs/magic_shop.png")
	elif frames == 55:
		# 在铺子里把「连锁闪电」祝成祝福卷轴
		_check("连锁闪电进铺前是普通",
				SpellBook.scroll_kind("chain_lightning") == SpellBook.ScrollKind.PLAIN)
		_shop._toggle("chain_lightning")
		_check("铺子里祝完就变祝福", SpellBook.is_blessed("chain_lightning"))
		_shop.close()
		# 打开背包 → 点法杖 → 武器附魔二级菜单
		_bu = get_tree().current_scene.get_node("BookUI")
		_bu.open()
		_bu._open_enchant()
		_check("武器附魔菜单打开", _bu._enchant.visible)
	elif frames == 65:
		var slots: int = _bu._enchant_slots.get_child_count()
		var listed: int = _bu._enchant_list.get_child_count()
		_check("杖上 3 个槽位（实际 %d）" % slots, slots == SpellBook.WEAPON_SLOTS)
		print("[附魔菜单] 可附魔条目数（含角标）=%d" % listed)
		# 把祝福卷轴附到杖上
		SpellBook.attach_scroll("chain_lightning")
		_check("附魔后杖上有它", "chain_lightning" in SpellBook.weapon_scrolls)
		_check("附魔后背包里没了", SpellBook.scroll_count("chain_lightning") == 0)
	elif frames == 80:
		get_viewport().get_texture().get_image().save_png("res://docs/weapon_enchant.png")
		print("[截图] docs/weapon_enchant.png")
	elif frames == 88:
		# 杖上的主动型卷轴是被「普通攻击」带动的，这里直接点一次看冷却
		_check("普通攻击带动杖上卷轴", SpellBook.cast_weapon_scrolls())
		_check("卷轴进了冷却", float(SpellBook.cooldowns.get("chain_lightning", 0.0)) > 0.0)
		_check("E 键只放魔法书，不再顺带放杖上卷轴",
				not ("chain_lightning" in [SpellBook.active_id()]))
	elif frames == 95:
		get_tree().quit()
