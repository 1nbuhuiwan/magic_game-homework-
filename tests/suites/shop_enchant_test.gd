extends Node
## 魔法铺 / 魔法背包 / 武器附魔的界面与数据契约。
##
## 只通过实际按钮、键盘输入与公开接口验证，不碰私有字段或私有方法。
## 截图走 Shot.shot（无头模式自动跳过）。

const Shot := preload("res://tests/support/screenshot.gd")

var _fails := 0
var _town: Node
var _bu: CanvasLayer


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	SpellBook.reset()
	Dimensions.select("forest")
	HeroStats.setup("")
	_town = load("res://scenes/town/town.tscn").instantiate()
	get_tree().root.add_child(_town)
	get_tree().current_scene = _town
	await _wait(24)
	_bu = _town.get_node("BookUI") as CanvasLayer

	# ── 魔法铺：实际按钮祝成祝福卷轴 ────────────────────────────────
	var shop := get_tree().get_first_node_in_group("magic_shop")
	_check("镇里有魔法铺和背包界面", shop != null and _bu != null)
	var keeper := _town.get_node("Props/ShopKeeper/InteractionArea")
	_check("店主的提示语 = %s" % keeper.get_prompt(), keeper.get_prompt() != "")
	keeper.interact()
	_check("按 F 打开魔法铺", shop.is_modal_open())
	await _press_key(KEY_B)
	_check("魔法铺开启时按 B 不打开背包",
			shop.is_modal_open() and not _bu.is_modal_open())
	await _wait(2)
	Shot.shot(self, "user://test_magic_shop.png")
	_check("连锁闪电进铺前是普通",
			SpellBook.scroll_kind("chain_lightning") == SpellBook.ScrollKind.PLAIN)
	var shop_btn := _button_with_tooltip(shop, "连锁闪电")
	_check("魔法铺里有连锁闪电的实际按钮", shop_btn != null)
	if shop_btn != null:
		shop_btn.pressed.emit()
	_check("点铺子里的卷轴后变成祝福", SpellBook.is_blessed("chain_lightning"))
	shop.close()
	_check("关闭魔法铺", not shop.is_modal_open())

	# ── B 打开背包：布局、素材与默认详情 ────────────────────────────
	await _press_key(KEY_B)
	_check("按 B 打开魔法背包", _bu.is_modal_open())
	await _wait(2)
	Shot.shot(self, "user://test_bag.png")

	var title := _label("BagTitle")
	_check("标题是金色「魔法背包」", title != null and title.text == "魔法背包")
	var close_btn := _button("BagCloseButton")
	_check("有醒目的关闭按钮", close_btn != null and close_btn.visible)
	var slots_ok := true
	for i in SpellBook.MAX_EQUIP:
		if _button("EquipSlot%d" % i) == null:
			slots_ok = false
	_check("出战栏正好 6 格", slots_ok)
	var book_cards := _count_buttons("Book_")
	var scroll_cards := _count_buttons("Scroll_")
	_check("书库 13 本逐本封面（实际 %d）" % book_cards, book_cards == 13)
	_check("卷轴库 14 种逐张图标（实际 %d）" % scroll_cards, scroll_cards == 14)

	var assets_ok := true
	for id in SpellBook.book_ids():
		var card := _button("Book_%s" % id)
		var icon := card.find_child("Icon", true, false) as TextureRect if card != null else null
		if icon == null or icon.texture == null \
				or not icon.texture.resource_path.contains("/books/%s.png" % id) \
				or icon.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
			assets_ok = false
	for id in SpellBook.scroll_ids():
		var card2 := _button("Scroll_%s" % id)
		var icon2 := card2.find_child("Icon", true, false) as TextureRect if card2 != null else null
		if icon2 == null or icon2.texture == null \
				or not icon2.texture.resource_path.contains("/scrolls/%s.png" % id) \
				or icon2.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
			assets_ok = false
	_check("书与卷轴都使用逐本/逐张图标且 Nearest", assets_ok)

	var icons_ok := true
	for node in _bu.find_children("*", "TextureRect", true, false):
		var icon := node as TextureRect
		if icon == null:
			continue
		if icon.size != Vector2(64.0, 64.0) \
				or icon.expand_mode != TextureRect.EXPAND_IGNORE_SIZE:
			icons_ok = false
		var parent := icon.get_parent() as Control
		if parent != null and not parent.get_global_rect().encloses(icon.get_global_rect()):
			icons_ok = false
	_check("图标统一 64×64 且不超出父控件", icons_ok)

	var book_name: Label = null
	var spark_btn := _button("Book_spark")
	if spark_btn != null:
		book_name = spark_btn.find_child("Name", true, false) as Label
	var equip_cap: Label = null
	var equip0_btn := _button("EquipSlot0")
	if equip0_btn != null:
		equip_cap = equip0_btn.find_child("Caption", true, false) as Label
	_check("书库名称与出战栏字号提高",
			book_name != null and book_name.get_theme_font_size("font_size") >= 15
			and equip_cap != null and equip_cap.get_theme_font_size("font_size") >= 15)

	var no_zero_star := true
	for id in SpellBook.book_ids():
		var card := _button("Book_%s" % id)
		var footer := card.find_child("Footer", true, false) as Label \
				if card != null else null
		if footer != null and footer.text.contains("0★"):
			no_zero_star = false
	_check("零星魔法书不标 0★", no_zero_star)

	_check("新打开默认就有详情",
			_detail("DetailName") != "" and _detail("DetailMeta") != ""
			and _detail("DetailStats") != "" and _detail("DetailAction") != "")

	# 悬停 / 键盘焦点驱动详情栏
	var spark_card := _button("Book_spark")
	if spark_card != null:
		spark_card.mouse_entered.emit()
	_check("悬停火花显示名称、属性与真实威力冷却",
			_detail("DetailName").contains("火花")
			and _detail("DetailMeta").contains("魔法书")
			and _detail("DetailStats").contains("威力 12")
			and _detail("DetailStats").contains("1.6s"))
	_check("固定详情物品不重复悬浮 tooltip",
			spark_card != null and spark_card.tooltip_text == ""
			and _button("Scroll_vitality") != null
			and _button("Scroll_vitality").tooltip_text == "")
	var vitality_card := _button("Scroll_vitality")
	if vitality_card != null:
		vitality_card.grab_focus()
	await _wait(1)
	_check("键盘焦点显示祝福卷轴详情与可执行动作",
			_detail("DetailName").contains("生命力")
			and _detail("DetailStats").contains("被动")
			and _detail("DetailStats").contains("附魔期间生效")
			and _detail("DetailAction").contains("武器附魔"))
	SpellBook.set_blessed("vitality", false)
	await _wait(1)
	var plain_vitality_card := _button("Scroll_vitality")
	if plain_vitality_card != null:
		plain_vitality_card.mouse_entered.emit()
	_check("撤销祝福后普通生命力卷轴显示使用后永久生效",
			_detail("DetailStats").contains("使用后永久生效")
			and _detail("DetailStats").contains("生命上限 +15%")
			and not _detail("DetailStats").contains("附魔期间生效"))
	SpellBook.set_blessed("vitality", true)
	await _wait(1)
	var cloak_card := _button("Scroll_flame_cloak")
	if cloak_card != null:
		cloak_card.mouse_entered.emit()
	_check("持续领域显示每秒威力与持续秒数",
			_detail("DetailStats").contains("16/秒")
			and _detail("DetailStats").contains("持续领域"))

	# 森林控制与其他维度不同，不出现错误按键文案
	if spark_card != null:
		spark_card.mouse_entered.emit()
	_check("森林控制：魔法书详情不提示按 E",
			_detail("DetailHint").contains("森林") and not _detail("DetailHint").contains("按 E"))
	if cloak_card != null:
		cloak_card.mouse_entered.emit()
	_check("森林控制：普通卷轴详情不提示按 K 施放",
			_detail("DetailHint").contains("森林") and not _detail("DetailHint").contains("按 K"))
	Dimensions.select("desert")
	HeroStats.setup("skeleton")
	_bu.open()
	await _wait(1)
	if _button("Book_spark") != null:
		_button("Book_spark").mouse_entered.emit()
	_check("其他维度：魔法书详情提示按 E",
			_detail("DetailHint").contains("按 E"))
	if _button("Scroll_flame_cloak") != null:
		_button("Scroll_flame_cloak").mouse_entered.emit()
	_check("骷髅人：卷轴详情不提示按 K 施放",
			_detail("DetailHint").contains("近战") and not _detail("DetailHint").contains("按 K"))
	Dimensions.select("forest")
	HeroStats.setup("")
	_bu.open()
	await _wait(1)

	# ── 点书库装备、点出战槽卸下、普通卷轴不消耗 ───────────────────
	_click("Book_spark")
	_check("点书库把火花装进第 1 格",
			SpellBook.equipped[0] == "spark" and SpellBook.active_id() == "spark")
	await _wait(1)
	var spark_icon := _icon("Book_spark")
	var meteor_icon := _icon("Book_meteor")
	_check("当前书显示摊开态、其余显示封面",
			spark_icon != null and spark_icon.texture != null
			and spark_icon.texture.resource_path.ends_with("books/open/spark.png")
			and meteor_icon != null and meteor_icon.texture != null
			and meteor_icon.texture.resource_path.ends_with("books/meteor.png"))
	_check("当前书标识「当前」、已装书标识「已装」",
			_button("Book_spark") != null and _has_label(_button("Book_spark"), "当前")
			and _button("EquipSlot0") != null and _has_label(_button("EquipSlot0"), "当前"))

	var slot0_for_detail := _button("EquipSlot0")
	if slot0_for_detail != null:
		slot0_for_detail.mouse_entered.emit()
	_check("选中出战槽显示对应书详情", _detail("DetailName").contains("火花"))
	SpellBook.unequip(0)
	await _wait(1)
	_check("同一出战槽清空后详情重读为空槽", _detail("DetailName") == "空槽位")
	SpellBook.equip(0, "meteor")
	await _wait(1)
	_check("同一出战槽更换内容后详情跟随新书",
			_detail("DetailName").contains("陨星"))
	SpellBook.equip(0, "spark")
	await _wait(1)

	var cloak_before := SpellBook.scroll_count("flame_cloak")
	_click("Scroll_flame_cloak")
	_check("点普通卷轴装进出战栏且不消耗",
			SpellBook.scroll_count("flame_cloak") == cloak_before
			and SpellBook.is_equipped("flame_cloak"))
	var cloak_icon := _icon("Scroll_flame_cloak")
	_check("普通卷轴用 scrolls/ 逐张图标",
			cloak_icon != null and cloak_icon.texture != null
			and cloak_icon.texture.resource_path.contains("/scrolls/flame_cloak.png"))

	_click("EquipSlot0")
	_check("点出战槽卸下火花", not SpellBook.is_equipped("spark") and SpellBook.equipped[0] == "")

	# ── 满栏醒目反馈 ────────────────────────────────────────────────
	for id in ["meteor", "absolute_zero", "abyss_gaze", "primal_storm", "mana_overload"]:
		_click("Book_%s" % id)
	await _wait(1)
	var equip_count := _label("EquipCount")
	_check("填满 6 格后计数显示 6 / 6",
			equip_count != null and equip_count.text.contains("6 / 6"))
	var before_full := SpellBook.equipped.duplicate()
	_click("Book_sanctuary")
	await _wait(1)
	var notice := _label("BagNotice")
	var notice_box := _control("BagNoticeBox")
	_check("满栏再点第 7 件：不顶替原有装备并醒目提示",
			SpellBook.equipped == before_full and not SpellBook.is_equipped("sanctuary")
			and notice_box != null and notice_box.visible
			and notice != null and notice.text.contains("满"))
	_click("EquipSlot2")
	await _wait(1)
	var notice_box2 := _control("BagNoticeBox")
	_check("卸下一件后满栏提示清除",
			notice_box2 != null and not notice_box2.visible and not SpellBook.is_equipped("absolute_zero"))
	_click("Book_sanctuary")
	_check("空出槽位后可继续装备到该格",
			SpellBook.equipped[2] == "sanctuary" and SpellBook.is_equipped("sanctuary"))

	# ── 点祝福卷轴进入武器附魔 ──────────────────────────────────────
	_click("Scroll_chain_lightning")
	_check("点祝福卷轴进入武器附魔且不占出战栏",
			_bu.is_enchant_open() and not SpellBook.is_equipped("chain_lightning"))
	await _wait(1)
	var staff_card := _control("EnchantStaffCard")
	var detail_name_label := _label("EnchantDetailName")
	var rows2_staff_y := staff_card.position.y if staff_card != null else -1.0
	var rows2_detail_y := detail_name_label.position.y if detail_name_label != null else -1.0
	var ench_layer := _control("EnchantLayer")
	var ench_focus := get_viewport().gui_get_focus_owner()
	_check("附魔打开后焦点进入附魔层",
			ench_layer != null and ench_focus != null
			and ench_layer.is_ancestor_of(ench_focus))
	var backdrop := _control("EnchantBackdrop")
	var vp_rect := get_viewport().get_visible_rect()
	_check("附魔遮罩覆盖全屏",
			backdrop != null
			and backdrop.get_global_rect().size.x >= vp_rect.size.x - 0.5
			and backdrop.get_global_rect().size.y >= vp_rect.size.y - 0.5)
	var bag_close_probe := _button("BagCloseButton")
	await _wait(1)
	var focus_after_probe := get_viewport().gui_get_focus_owner()
	_check("附魔期间主背包按钮无法取得焦点",
			bag_close_probe != null
			and bag_close_probe.get_focus_mode_with_override() == Control.FOCUS_NONE
			and ench_layer != null and focus_after_probe != null
			and ench_layer.is_ancestor_of(focus_after_probe))
	var before_equipped := SpellBook.equipped.duplicate()
	var before_weapon := SpellBook.weapon_scrolls.duplicate()
	if bag_close_probe != null:
		await _real_click_at(bag_close_probe.get_global_rect().get_center())
	var equip_probe := _button("EquipSlot0")
	if equip_probe != null:
		await _real_click_at(equip_probe.get_global_rect().get_center())
	await _wait(1)
	_check("附魔期间真实点击主界面位置不穿透",
			_bu.is_modal_open() and _bu.is_enchant_open()
			and SpellBook.equipped == before_equipped
			and SpellBook.weapon_scrolls == before_weapon)
	Shot.shot(self, "user://test_weapon_enchant.png")
	var ench_title := _label("EnchantTitleLabel")
	_check("附魔二级面板标题「武器附魔」",
			ench_title != null and ench_title.text == "武器附魔")
	var eslots_ok := true
	for i in SpellBook.WEAPON_SLOTS:
		if _button("EnchantSlot%d" % i) == null:
			eslots_ok = false
	_check("附魔面板正好 3 个法杖槽", eslots_ok)
	_check("展示全部可附魔的祝福卷轴",
			_count_buttons("EnchantScroll_") == _blessed_with_stock())

	await _real_click("EnchantScroll_vitality")
	await _wait(1)
	_check("真实点击祝福卷轴附到法杖并消耗背包那张",
			SpellBook.weapon_scrolls[0] == "vitality"
			and SpellBook.scroll_count("vitality") == 0)
	_check("附在杖上的卷轴详情不显示剩余×0",
			_detail("EnchantDetailName").contains("生命力")
			and _detail("EnchantDetailMeta").contains("已附")
			and not _detail("EnchantDetailMeta").contains("剩余 ×0"))
	_check("插拔卷轴时附魔面板行数不跳动",
			staff_card != null and is_equal_approx(staff_card.position.y, rows2_staff_y))
	var slot_icon := _icon("EnchantSlot0")
	_check("法杖槽显示逐张卷轴图标",
			slot_icon != null and slot_icon.texture != null
			and slot_icon.texture.resource_path.contains("/scrolls/vitality.png"))

	_click("EnchantScroll_focus")
	await _wait(1)
	_check("6→5 时附魔面板位置不跳动",
			_count_buttons("EnchantScroll_") == 5
			and staff_card != null and is_equal_approx(staff_card.position.y, rows2_staff_y)
			and detail_name_label != null
			and is_equal_approx(detail_name_label.position.y, rows2_detail_y))
	_click("EnchantScroll_chain_lightning")
	await _wait(1)
	_check("法杖可附满 3 个槽",
			_weapon_filled() == SpellBook.WEAPON_SLOTS
			and SpellBook.weapon_scrolls.has("chain_lightning"))

	var before_staff := SpellBook.weapon_scrolls.duplicate()
	_click("EnchantScroll_greed")
	await _wait(1)
	var ench_notice := _label("EnchantNotice")
	var ench_notice_box := _control("EnchantNoticeBox")
	_check("满槽再点卷轴：不覆盖已有附魔并醒目提示",
			SpellBook.weapon_scrolls == before_staff
			and ench_notice_box != null and ench_notice_box.visible
			and ench_notice != null and ench_notice.text.contains("满"))
	var slot_count := _label("EnchantSlotCount")
	_check("槽位计数显示 3 / 3 已满",
			slot_count != null and slot_count.text.contains("3 / 3")
			and slot_count.text.contains("满"))

	_click("EnchantSlot0")
	await _wait(1)
	_check("点已附槽位拔下，卷轴回到背包",
			SpellBook.weapon_scrolls[0] == "" and SpellBook.scroll_count("vitality") == 1)
	_check("拔下后祝福卷轴回到可附魔列表",
			_button("EnchantScroll_vitality") != null)
	var ench_notice_box2 := _control("EnchantNoticeBox")
	_check("拔下后满槽提示清除",
			ench_notice_box2 != null and not ench_notice_box2.visible)
	_click("EnchantSlot1")
	await _wait(1)
	_click("EnchantSlot2")
	await _wait(1)
	_check("主动型祝福卷轴也能拔下回背包",
			_weapon_filled() == 0 and SpellBook.scroll_count("chain_lightning") == 1)

	# ── 14 种祝福全部容纳 + 空库提示 ─────────────────────────────────
	for id in SpellBook.all_scroll_ids():
		SpellBook.set_blessed(id, true)
	await _wait(1)
	var rows3_staff_y := staff_card.position.y if staff_card != null else -1.0
	var rows3_detail_y := detail_name_label.position.y if detail_name_label != null else -1.0
	var listed_14 := _count_buttons("EnchantScroll_") == 14
	var in_bounds := true
	var panel_rect := Rect2(280.0, 30.0, 1040.0, 840.0)
	for node in _bu.find_children("EnchantScroll_*", "Button", true, false):
		var card := node as Button
		if card == null or not card.is_visible_in_tree() \
				or not panel_rect.encloses(card.get_global_rect()):
			in_bounds = false
	_check("14 种祝福卷轴全部容纳且不越界（%d）" % _count_buttons("EnchantScroll_"),
			listed_14 and in_bounds)
	_check("14 种祝福都在卷轴库里且逐张图标",
			SpellBook.scroll_ids().size() == 14
			and _icon("EnchantScroll_chain_lightning") != null
			and _icon("EnchantScroll_focus") != null)

	for id in SpellBook.all_scroll_ids():
		SpellBook.set_blessed(id, false)
	await _wait(1)
	var rows1_staff_y := staff_card.position.y if staff_card != null else -1.0
	var rows1_detail_y := detail_name_label.position.y if detail_name_label != null else -1.0
	_check("附魔面板按 1/2/3 行自适应居中",
			rows1_staff_y > rows2_staff_y and rows2_staff_y > rows3_staff_y
			and rows1_detail_y < rows2_detail_y and rows2_detail_y < rows3_detail_y
			and is_equal_approx(rows1_staff_y - rows3_staff_y, 122.0)
			and is_equal_approx(rows3_detail_y - rows1_detail_y, 122.0))
	var empty_hint := _label("EnchantEmptyHint")
	_check("空库提示可见并指向落叶镇魔法铺",
			_count_buttons("EnchantScroll_") == 0
			and empty_hint != null and empty_hint.is_visible_in_tree()
			and empty_hint.text.contains("没有") and empty_hint.text.contains("魔法铺"))
	for id in SpellBook.DEFAULT_BLESSED:
		SpellBook.set_blessed(id, true)
	await _wait(1)
	_check("恢复默认祝福后附魔面板回到 2 行",
			staff_card != null and is_equal_approx(staff_card.position.y, rows2_staff_y))

	# ── Esc 逐层返回、法杖/关闭按钮、B 开关 ─────────────────────────
	await _press_key(KEY_ESCAPE)
	_check("Esc 先关闭附魔面板回到背包",
			_bu.is_modal_open() and not _bu.is_enchant_open())
	await _press_key(KEY_ESCAPE)
	_check("再按 Esc 关闭背包", not _bu.is_modal_open())

	await _press_key(KEY_B)
	_check("按 B 再次打开背包", _bu.is_modal_open())
	await _wait(1)
	await _real_click("StaffButton")
	await _wait(1)
	var focus_in_ench := get_viewport().gui_get_focus_owner()
	var ench_layer2 := _control("EnchantLayer")
	_check("真实点击法杖打开附魔且焦点进入附魔",
			_bu.is_enchant_open() and ench_layer2 != null
			and focus_in_ench != null and ench_layer2.is_ancestor_of(focus_in_ench))
	_click("EnchantCloseButton")
	_check("鼠标点附魔关闭按钮回背包",
			_bu.is_modal_open() and not _bu.is_enchant_open())
	await _wait(1)
	_check("关闭附魔后焦点还原到法杖按钮",
			get_viewport().gui_get_focus_owner() == _button("StaffButton"))
	_click("StaffButton")
	_click("EnchantDoneButton")
	_check("鼠标点「返回背包」回背包",
			_bu.is_modal_open() and not _bu.is_enchant_open())
	_click("BagCloseButton")
	_check("鼠标点背包关闭按钮关闭背包", not _bu.is_modal_open())
	await _press_key(KEY_B)
	await _press_key(KEY_B)
	_check("B 可再次关闭背包", not _bu.is_modal_open())

	# ── 施放 / 冷却 / 存档往返（公开接口，保留旧覆盖）───────────────
	SpellBook.reset()
	Dimensions.select("ocean")
	HeroStats.setup("shark")
	_bu.open()
	await _wait(1)
	SpellBook.set_blessed("chain_lightning", true)
	_bu.open_enchant()
	await _wait(1)
	_click("EnchantScroll_chain_lightning")
	await _wait(1)
	_check("主动型祝福卷轴附到法杖上",
			SpellBook.weapon_scrolls.has("chain_lightning"))
	_check("普通攻击带动杖上卷轴并进入冷却",
			SpellBook.cast_weapon_scrolls()
			and float(SpellBook.cooldowns.get("chain_lightning", 0.0)) > 0.0)
	_bu.close()
	await _wait(1)
	_bu.open()
	await _wait(1)
	_click("Scroll_flame_cloak")
	await _wait(1)
	_check("再点普通卷轴装进装备栏不消耗",
			SpellBook.scroll_count("flame_cloak") == 1
			and SpellBook.is_equipped("flame_cloak"))
	SpellBook.active_slot = SpellBook.equipped.find("flame_cloak")
	var cloak_count := SpellBook.scroll_count("flame_cloak")
	_check("非森林非近战场景可攻击（E 不被短路）",
			HeroStats.can_attack() and not HeroStats.has_melee())
	_check("E 不放装备栏里的卷轴", not SpellBook.cast_active())
	_check("E 也没有消耗它", SpellBook.scroll_count("flame_cloak") == cloak_count)
	_check("K 手动放掉卷轴", SpellBook.release_active_scroll())
	_check("放完后格子清空且背包归零",
			SpellBook.scroll_count("flame_cloak") == 0
			and not SpellBook.is_equipped("flame_cloak"))
	_click("Scroll_tide_pulse")
	await _wait(1)
	var saved := SpellBook.to_dict()
	SpellBook.equipped.fill("")
	SpellBook.from_dict(saved)
	_check("存档往返后普通卷轴仍在装备栏",
			SpellBook.is_equipped("tide_pulse"))

	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()


# ── 测试工具 ───────────────────────────────────────────────────────────


func _check(label: String, ok: bool) -> void:
	print("TEST %s  %s" % ["PASS" if ok else "FAIL", label])
	if not ok:
		_fails += 1


func _wait(frames: int = 1) -> void:
	for _i in frames:
		await get_tree().process_frame


func _press_key(keycode: Key) -> void:
	var down := InputEventKey.new()
	down.physical_keycode = keycode
	down.keycode = keycode
	down.pressed = true
	Input.parse_input_event(down)
	await _wait(2)
	var up := InputEventKey.new()
	up.physical_keycode = keycode
	up.keycode = keycode
	up.pressed = false
	Input.parse_input_event(up)
	await _wait(1)


func _button(node_name: String) -> Button:
	if _bu == null:
		return null
	return _bu.find_child(node_name, true, false) as Button


func _label(node_name: String) -> Label:
	if _bu == null:
		return null
	return _bu.find_child(node_name, true, false) as Label


func _control(node_name: String) -> Control:
	if _bu == null:
		return null
	return _bu.find_child(node_name, true, false) as Control


func _icon(button_name: String) -> TextureRect:
	var b := _button(button_name)
	if b == null:
		return null
	return b.find_child("Icon", true, false) as TextureRect


func _detail(node_name: String) -> String:
	var l := _label(node_name)
	return l.text if l != null else ""


func _click(node_name: String) -> void:
	var b := _button(node_name)
	if b != null:
		b.pressed.emit()


func _real_click(node_name: String) -> void:
	var b := _button(node_name)
	if b != null:
		await _real_click_at(b.get_global_rect().get_center())


func _real_click_at(pos: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pos
	down.global_position = pos
	down.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(down, true)
	await _wait(1)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	up.global_position = pos
	get_viewport().push_input(up, true)
	await _wait(1)


func _count_buttons(prefix: String) -> int:
	if _bu == null:
		return 0
	return _bu.find_children(prefix + "*", "Button", true, false).size()


func _has_label(root_node: Node, text: String) -> bool:
	if root_node == null:
		return false
	for node in root_node.find_children("*", "Label", true, false):
		var l := node as Label
		if l != null and l.text == text:
			return true
	return false


func _button_with_tooltip(root_node: Node, needle: String) -> Button:
	for node in root_node.find_children("*", "Button", true, false):
		var b := node as Button
		if b != null and b.tooltip_text.contains(needle):
			return b
	return null


func _weapon_filled() -> int:
	var n := 0
	for sid in SpellBook.weapon_scrolls:
		if sid != "":
			n += 1
	return n


func _blessed_with_stock() -> int:
	var n := 0
	for id in SpellBook.scroll_ids():
		if SpellBook.is_blessed(id):
			n += 1
	return n
