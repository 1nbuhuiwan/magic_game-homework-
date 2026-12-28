extends CanvasLayer
## 魔法背包与武器附魔。
##
## 1600×900 深蓝夜空背景上的对称双页面板：
##   左页 —— 6 格出战栏 + 13 本魔法书库
##   右页 —— 学徒法杖 + 3 个附魔槽 + 14 种卷轴库
##   底部 —— 稳定详情栏（悬停 / 键盘焦点更新）
## 点法杖或祝福卷轴进入同风格的「武器附魔」二级面板。
##
## 界面仍全部由代码搭建；自绘装饰在 `bag_art.gd`，独立样式在 `ui_theme.gd`。

const BagArt := preload("res://scripts/ui/bag_art.gd")

const BOOK_TEX_DIR := "res://assets/sprites/ui/books/"
const SCROLL_TEX_DIR := "res://assets/sprites/ui/scrolls/"
const STAFF_TEX_PATH := "res://assets/ui/icons/staff/staff.png"

const STAFF_ID := "__staff__"
const EMPTY_ID := "__empty__"

# ── 布局数据（1600×900 基准）────────────────────────────────────────────
const LEFT_INNER_X := 244.0
const RIGHT_INNER_X := 836.0
const INNER_WIDTH := 520.0
const HEADER_Y := 122.0
const SECTION_Y := 284.0
const TOP_Y := 158.0
const GRID_Y := 312.0
const FOOTER_Y := 724.0

const GRID_COLS := 5
const CARD_SIZE := Vector2(98.0, 128.0)
const CARD_GAP := Vector2(6.0, 10.0)
const EQUIP_SLOT_SIZE := Vector2(80.0, 102.0)
const EQUIP_SLOT_GAP := 8.0

const STAFF_CARD_POS := Vector2(845.0, 158.0)
const STAFF_CARD_SIZE := Vector2(124.0, 116.0)
const MINI_SLOT_SIZE := Vector2(116.0, 116.0)
const MINI_SLOT_X0 := 979.0
const MINI_SLOT_STEP := 126.0

const DETAIL_ICON_FRAME := Rect2(250.0, 790.0, 80.0, 80.0)
const DETAIL_ICON_POS := Vector2(258.0, 798.0)
const DETAIL_INFO_X := 344.0
const DETAIL_RIGHT_X := 1068.0
const DETAIL_RIGHT_W := 276.0

const ENCH_SLOT_SIZE := Vector2(140.0, 140.0)
const ENCH_SLOT_X0 := 566.0
const ENCH_SLOT_STEP := 164.0
const ENCH_SLOT_Y := 162.0
const ENCH_SLOT_CAPTION_Y := 304.0
const ENCH_GRID_X := 340.0
const ENCH_GRID_Y := 360.0
const ENCH_GRID_W := 920.0
const ENCH_CELL_SIZE := Vector2(176.0, 112.0)
const ENCH_CELL_GAP := Vector2(10.0, 10.0)
const ENCH_DETAIL_ICON_POS := Vector2(330.0, 739.0)
const ENCH_DETAIL_INFO_X := 406.0
const ENCH_DETAIL_RIGHT_X := 978.0
const ENCH_DETAIL_RIGHT_W := 294.0

var _root: Control
var _bag_layer: Control
var _canvas: Control
var _backdrop: Control
var _enchant: Control
var _enchant_art: Control
var _enchant_canvas: Control
var _enchant_list_canvas: Control

var _notice_box: Panel
var _notice: Label
var _notice_tween: Tween
var _enchant_notice_box: Panel
var _enchant_notice: Label
var _enchant_notice_tween: Tween

var _detail_icon_frame: Panel
var _detail_icon: TextureRect
var _detail_empty: Label
var _detail_name: Label
var _detail_meta: Label
var _detail_stats: Label
var _detail_action: Label
var _detail_hint: Label
var _detail_keys: Label

var _enchant_detail_icon: TextureRect
var _enchant_empty: Label
var _enchant_detail_name: Label
var _enchant_detail_meta: Label
var _enchant_detail_stats: Label
var _enchant_detail_action: Label
var _enchant_detail_hint: Label
var _enchant_detail_keys: Label

var _equip_count: Label
var _book_count: Label
var _enchant_count: Label
var _scroll_count: Label
var _enchant_slot_count: Label
var _enchant_pips: Label
var _enchant_tip: Label
var _enchant_avail_count: Label

var _selected_key: String = ""
var _enchant_selected_key: String = ""
var _enchant_return_key: String = ""
var _buttons_by_key: Dictionary = {}
var _enchant_buttons_by_key: Dictionary = {}
var _focus_after_refresh: String = ""
var _focus_in_enchant: bool = false
var _focus_queued: bool = false
var _tex_cache: Dictionary = {}

var _enchant_title_label: Label
var _enchant_subtitle: Label
var _enchant_staff_title: Label
var _enchant_slots_title: Label
var _enchant_staff_panel: Panel
var _enchant_info_panel: Panel
var _enchant_list_title: Label
var _enchant_done_button: Button
var _enchant_close_button: Button


func _ready() -> void:
	layer = 8
	add_to_group("modal_ui")
	_root = Control.new()
	_root.name = "BagRoot"
	_set_full_rect(_root)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_backdrop = BagArt.new()
	_backdrop.name = "BagBackdrop"
	_backdrop.variant = BagArt.VARIANT_BAG
	_set_full_rect(_backdrop)
	_root.add_child(_backdrop)

	_bag_layer = Control.new()
	_bag_layer.name = "BagLayer"
	_set_full_rect(_bag_layer)
	_bag_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bag_layer)
	_build_bag()

	_enchant = Control.new()
	_enchant.name = "EnchantLayer"
	_set_full_rect(_enchant)
	_enchant.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enchant.visible = false
	_root.add_child(_enchant)

	_enchant_art = BagArt.new()
	_enchant_art.name = "EnchantBackdrop"
	_enchant_art.variant = BagArt.VARIANT_ENCHANT
	_set_full_rect(_enchant_art)
	_enchant.add_child(_enchant_art)
	_build_enchant()

	SpellBook.changed.connect(_refresh)
	_root.visible = false
	_refresh()


## 背包（含武器附魔二级面板）是否打开。
func is_modal_open() -> bool:
	return _root != null and _root.visible


## 武器附魔二级面板是否打开。
func is_enchant_open() -> bool:
	return _enchant != null and _enchant.visible


func toggle() -> void:
	if _root.visible:
		close()
	else:
		open()


func open() -> void:
	_root.visible = true
	_enchant.visible = false
	_clear_bag_notice()
	_clear_enchant_notice()
	_selected_key = ""
	_enchant_return_key = ""
	_set_bag_focus_enabled(true)
	_refresh()
	_queue_focus(_selected_key)


func close() -> void:
	_root.visible = false
	if _enchant != null:
		_enchant.visible = false
	_clear_bag_notice()
	_clear_enchant_notice()
	_enchant_return_key = ""
	_set_bag_focus_enabled(true)
	var holder := get_viewport().gui_get_focus_owner()
	if holder != null and _root.is_ancestor_of(holder):
		holder.release_focus()


## 打开武器附魔二级面板。`focus_id` 可传法杖 / 卷轴 id；空 = 自动选已附卷轴。
func open_enchant(focus_id: String = "") -> void:
	if not _root.visible:
		open()
	var holder := get_viewport().gui_get_focus_owner()
	if not _buttons_by_key.has(_enchant_return_key):
		if holder != null and _bag_layer.is_ancestor_of(holder):
			var holder_key := str(holder.get_meta("item_key", ""))
			if _buttons_by_key.has(holder_key):
				_enchant_return_key = holder_key
	if not _buttons_by_key.has(_enchant_return_key):
		_enchant_return_key = _selected_key if _buttons_by_key.has(_selected_key) \
				else _default_bag_key()
	_set_bag_focus_enabled(false)
	if holder != null and _bag_layer.is_ancestor_of(holder):
		holder.release_focus()
	_resolve_enchant_selection(focus_id)
	_clear_enchant_notice()
	_enchant.visible = true
	_refresh_enchant()
	_queue_focus(_enchant_selected_key, true)


## 关闭武器附魔，回到背包。
func close_enchant() -> void:
	if _enchant != null:
		_enchant.visible = false
	_clear_enchant_notice()
	_set_bag_focus_enabled(true)
	if _root.visible:
		_refresh_bag_selection()
		_update_bag_detail()
		var target := _enchant_return_key
		if not _buttons_by_key.has(target):
			target = _selected_key
		if target != "":
			_queue_focus(target)
	_enchant_return_key = ""


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("book_bag"):
		if not is_modal_open() and _other_modal_open():
			get_viewport().set_input_as_handled()
			return
		toggle()
		get_viewport().set_input_as_handled()
		return
	if is_modal_open() and event.is_action_pressed("cancel"):
		if is_enchant_open():
			close_enchant()
		else:
			close()
		get_viewport().set_input_as_handled()


func _other_modal_open() -> bool:
	for node in get_tree().get_nodes_in_group("modal_ui"):
		if node == self:
			continue
		if node.has_method("is_modal_open") and bool(node.call("is_modal_open")):
			return true
	return false


# ── 搭建主背包 ─────────────────────────────────────────────────────────


func _build_bag() -> void:
	var title := _make_label("魔法背包", Vector2(200.0, 36.0), Vector2(1200.0, 46.0),
			34, UITheme.BAG_GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, "BagTitle")
	title.add_theme_color_override("font_outline_color", Color(0.13, 0.07, 0.03))
	title.add_theme_constant_override("outline_size", 8)
	title.add_theme_color_override("font_shadow_color", Color(0.01, 0.02, 0.05, 0.85))
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.add_theme_constant_override("shadow_outline_size", 4)
	_bag_layer.add_child(title)

	# 左页标题 / 计数
	_bag_layer.add_child(_make_label("出战栏", Vector2(LEFT_INNER_X, HEADER_Y),
			Vector2(320.0, 24.0), 20, UITheme.BAG_GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT,
			"EquipTitle"))
	_equip_count = _make_label("已装 0 / 6",
			Vector2(LEFT_INNER_X + INNER_WIDTH - 220.0, HEADER_Y),
			Vector2(220.0, 24.0), 16, Color("#d8c28a"),
			HORIZONTAL_ALIGNMENT_RIGHT, "EquipCount")
	_bag_layer.add_child(_equip_count)
	_bag_layer.add_child(_make_label("魔法书库", Vector2(LEFT_INNER_X, SECTION_Y),
			Vector2(320.0, 22.0), 18, UITheme.BAG_GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT,
			"BookTitle"))
	_book_count = _make_label("0 本",
			Vector2(LEFT_INNER_X + INNER_WIDTH - 160.0, SECTION_Y),
			Vector2(160.0, 22.0), 15, Color("#93abc9"),
			HORIZONTAL_ALIGNMENT_RIGHT, "BookCount")
	_bag_layer.add_child(_book_count)

	# 右页标题 / 计数
	_bag_layer.add_child(_make_label("法器 · 学徒法杖", Vector2(RIGHT_INNER_X, HEADER_Y),
			Vector2(340.0, 24.0), 20, UITheme.BAG_GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT,
			"EnchantTitle"))
	_enchant_count = _make_label("已附 0 / 3",
			Vector2(RIGHT_INNER_X + INNER_WIDTH - 240.0, HEADER_Y),
			Vector2(240.0, 24.0), 16, Color("#d8c28a"),
			HORIZONTAL_ALIGNMENT_RIGHT, "EnchantCount")
	_bag_layer.add_child(_enchant_count)
	_bag_layer.add_child(_make_label("卷轴库", Vector2(RIGHT_INNER_X, SECTION_Y),
			Vector2(320.0, 22.0), 18, UITheme.BAG_GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT,
			"ScrollTitle"))
	_scroll_count = _make_label("0 种",
			Vector2(RIGHT_INNER_X + INNER_WIDTH - 160.0, SECTION_Y),
			Vector2(160.0, 22.0), 15, Color("#93abc9"),
			HORIZONTAL_ALIGNMENT_RIGHT, "ScrollCount")
	_bag_layer.add_child(_scroll_count)

	_bag_layer.add_child(_make_label("点击装备 · 点槽位卸下",
			Vector2(LEFT_INNER_X, FOOTER_Y), Vector2(INNER_WIDTH, 20.0), 13,
			Color("#7e93b3"), HORIZONTAL_ALIGNMENT_CENTER, "BagFooterLeft"))
	_bag_layer.add_child(_make_label("普通卷轴不消耗 · 祝福卷轴进附魔",
			Vector2(RIGHT_INNER_X, FOOTER_Y), Vector2(INNER_WIDTH, 20.0), 13,
			Color("#7e93b3"), HORIZONTAL_ALIGNMENT_CENTER, "BagFooterRight"))

	_build_bag_notice()
	_build_bag_detail()
	_canvas = Control.new()
	_canvas.name = "BagItems"
	_set_full_rect(_canvas)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag_layer.add_child(_canvas)

	var close_button := Button.new()
	close_button.name = "BagCloseButton"
	close_button.position = Vector2(1296.0, 54.0)
	close_button.size = Vector2(38.0, 38.0)
	close_button.text = "✕"
	close_button.tooltip_text = "关闭背包（B / Esc）"
	close_button.focus_mode = Control.FOCUS_ALL
	close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.apply_bag_close(close_button)
	close_button.pressed.connect(close)
	_bag_layer.add_child(close_button)


func _build_bag_notice() -> void:
	_notice_box = Panel.new()
	_notice_box.name = "BagNoticeBox"
	_notice_box.position = Vector2(420.0, 80.0)
	_notice_box.size = Vector2(760.0, 28.0)
	_notice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice_box.add_theme_stylebox_override("panel", UITheme.bag_notice_box())
	_notice_box.visible = false
	_bag_layer.add_child(_notice_box)
	_notice = _make_label("", Vector2.ZERO, _notice_box.size, 15, Color("#ffd37a"),
			HORIZONTAL_ALIGNMENT_CENTER, "BagNotice")
	_notice.offset_left = 0.0
	_notice.offset_top = 0.0
	_notice_box.add_child(_notice)


func _build_bag_detail() -> void:
	_detail_icon_frame = Panel.new()
	_detail_icon_frame.name = "DetailIconFrame"
	_detail_icon_frame.position = DETAIL_ICON_FRAME.position
	_detail_icon_frame.size = DETAIL_ICON_FRAME.size
	_detail_icon_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_icon_frame.add_theme_stylebox_override("panel", UITheme.bag_detail_slot())
	_bag_layer.add_child(_detail_icon_frame)
	_detail_icon = _icon_rect(null, DETAIL_ICON_POS, Vector2(64.0, 64.0), "DetailIcon")
	_bag_layer.add_child(_detail_icon)
	_detail_empty = _make_label("◇", DETAIL_ICON_FRAME.position + Vector2(0.0, 18.0),
			Vector2(80.0, 44.0), 28, Color("#3f5c86"), HORIZONTAL_ALIGNMENT_CENTER,
			"DetailEmptyMark")
	_bag_layer.add_child(_detail_empty)

	_detail_name = _make_label("", Vector2(DETAIL_INFO_X, 786.0), Vector2(660.0, 28.0),
			22, UITheme.BAG_GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, "DetailName")
	_detail_meta = _make_label("", Vector2(DETAIL_INFO_X, 814.0), Vector2(660.0, 22.0),
			15, Color("#9fc1e6"), HORIZONTAL_ALIGNMENT_LEFT, "DetailMeta")
	_detail_stats = _make_label("", Vector2(DETAIL_INFO_X, 838.0), Vector2(690.0, 26.0),
			16, UITheme.BAG_TEXT, HORIZONTAL_ALIGNMENT_LEFT, "DetailStats")
	_detail_name.clip_text = true
	_detail_meta.clip_text = true
	_detail_stats.clip_text = true
	_bag_layer.add_child(_detail_name)
	_bag_layer.add_child(_detail_meta)
	_bag_layer.add_child(_detail_stats)

	_detail_action = _make_label("", Vector2(DETAIL_RIGHT_X, 788.0),
			Vector2(DETAIL_RIGHT_W, 24.0), 16, UITheme.BAG_GOLD_HI,
			HORIZONTAL_ALIGNMENT_RIGHT, "DetailAction")
	_detail_hint = _make_label("", Vector2(DETAIL_RIGHT_X, 814.0),
			Vector2(DETAIL_RIGHT_W, 22.0), 13, Color("#8edbe8"),
			HORIZONTAL_ALIGNMENT_RIGHT, "DetailHint")
	_detail_keys = _make_label("Esc 逐层返回 · B 关闭",
			Vector2(DETAIL_RIGHT_X, 838.0), Vector2(DETAIL_RIGHT_W, 20.0), 12,
			Color("#6f86a8"), HORIZONTAL_ALIGNMENT_RIGHT, "DetailKeys")
	_detail_action.clip_text = true
	_detail_hint.clip_text = true
	_bag_layer.add_child(_detail_action)
	_bag_layer.add_child(_detail_hint)
	_bag_layer.add_child(_detail_keys)


# ── 搭建武器附魔二级面板 ───────────────────────────────────────────────


func _build_enchant() -> void:
	_enchant_title_label = _make_label("武器附魔", Vector2(280.0, 42.0), Vector2(1040.0, 42.0),
			32, UITheme.BAG_GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, "EnchantTitleLabel")
	_enchant_title_label.add_theme_color_override("font_outline_color", Color(0.13, 0.07, 0.03))
	_enchant_title_label.add_theme_constant_override("outline_size", 8)
	_enchant_title_label.add_theme_color_override("font_shadow_color", Color(0.01, 0.02, 0.05, 0.85))
	_enchant_title_label.add_theme_constant_override("shadow_offset_y", 3)
	_enchant_title_label.add_theme_constant_override("shadow_outline_size", 4)
	_enchant.add_child(_enchant_title_label)
	_enchant_subtitle = _make_label(
			"%s · 祝福卷轴附上后不消耗" % str(SpellBook.STAFF["name"]),
			Vector2(330.0, 84.0), Vector2(940.0, 20.0), 14, Color("#8fa0bd"),
			HORIZONTAL_ALIGNMENT_CENTER, "EnchantSubtitle")
	_enchant.add_child(_enchant_subtitle)

	_enchant_notice_box = Panel.new()
	_enchant_notice_box.name = "EnchantNoticeBox"
	_enchant_notice_box.position = Vector2(480.0, 108.0)
	_enchant_notice_box.size = Vector2(640.0, 26.0)
	_enchant_notice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enchant_notice_box.add_theme_stylebox_override("panel", UITheme.bag_notice_box())
	_enchant_notice_box.visible = false
	_enchant.add_child(_enchant_notice_box)
	_enchant_notice = _make_label("", Vector2.ZERO, _enchant_notice_box.size, 15,
			Color("#ffd37a"), HORIZONTAL_ALIGNMENT_CENTER, "EnchantNotice")
	_enchant_notice_box.add_child(_enchant_notice)

	_enchant_staff_title = _make_label("法器 · 学徒法杖", Vector2(318.0, 138.0),
			Vector2(220.0, 20.0), 15, UITheme.BAG_GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT,
			"EnchantStaffTitle")
	_enchant.add_child(_enchant_staff_title)
	_enchant_slots_title = _make_label("法杖附魔槽",
			Vector2(566.0, 138.0), Vector2(468.0, 20.0), 14, Color("#d8c28a"),
			HORIZONTAL_ALIGNMENT_CENTER, "EnchantSlotsTitle")
	_enchant.add_child(_enchant_slots_title)
	_enchant_slot_count = _make_label("已附 0 / 3", Vector2(1062.0, 138.0),
			Vector2(220.0, 20.0), 15, Color("#d8c28a"),
			HORIZONTAL_ALIGNMENT_RIGHT, "EnchantSlotCount")
	_enchant.add_child(_enchant_slot_count)

	_enchant_staff_panel = Panel.new()
	_enchant_staff_panel.name = "EnchantStaffCard"
	_enchant_staff_panel.position = Vector2(318.0, 162.0)
	_enchant_staff_panel.size = Vector2(220.0, 140.0)
	_enchant_staff_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enchant_staff_panel.add_theme_stylebox_override("panel", UITheme.bag_inner_panel())
	_enchant.add_child(_enchant_staff_panel)
	var staff_icon := _icon_rect(_tex_for(STAFF_ID), Vector2(78.0, 38.0),
			Vector2(64.0, 64.0), "EnchantStaffIcon")
	_enchant_staff_panel.add_child(staff_icon)

	_enchant_info_panel = Panel.new()
	_enchant_info_panel.name = "EnchantInfoCard"
	_enchant_info_panel.position = Vector2(1062.0, 162.0)
	_enchant_info_panel.size = Vector2(220.0, 140.0)
	_enchant_info_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enchant_info_panel.add_theme_stylebox_override("panel", UITheme.bag_inner_panel())
	_enchant.add_child(_enchant_info_panel)
	_enchant_pips = _make_label("◇ ◇ ◇", Vector2(8.0, 24.0), Vector2(204.0, 30.0),
			22, Color("#6f86a8"), HORIZONTAL_ALIGNMENT_CENTER, "EnchantPips")
	_enchant_info_panel.add_child(_enchant_pips)
	_enchant_tip = _make_label("点槽位拔下 · 点卷轴附上",
			Vector2(8.0, 60.0), Vector2(204.0, 54.0), 13, Color("#8fa0bd"),
			HORIZONTAL_ALIGNMENT_CENTER, "EnchantTip")
	_enchant_info_panel.add_child(_enchant_tip)

	_enchant_list_title = _make_label("可附魔的祝福卷轴", Vector2(318.0, 330.0),
			Vector2(420.0, 22.0), 18, UITheme.BAG_GOLD_HI,
			HORIZONTAL_ALIGNMENT_LEFT, "EnchantListTitle")
	_enchant.add_child(_enchant_list_title)
	_enchant_avail_count = _make_label("0 种", Vector2(1020.0, 330.0),
			Vector2(262.0, 22.0), 14, Color("#93abc9"),
			HORIZONTAL_ALIGNMENT_RIGHT, "EnchantAvailCount")
	_enchant.add_child(_enchant_avail_count)

	_build_enchant_detail()

	_enchant_list_canvas = Control.new()
	_enchant_list_canvas.name = "EnchantScrollList"
	_set_full_rect(_enchant_list_canvas)
	_enchant_list_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enchant.add_child(_enchant_list_canvas)
	_enchant_canvas = Control.new()
	_enchant_canvas.name = "EnchantSlots"
	_set_full_rect(_enchant_canvas)
	_enchant_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enchant.add_child(_enchant_canvas)

	_enchant_done_button = Button.new()
	_enchant_done_button.name = "EnchantDoneButton"
	_enchant_done_button.position = Vector2(1122.0, 822.0)
	_enchant_done_button.size = Vector2(144.0, 36.0)
	_enchant_done_button.text = "返回背包"
	_enchant_done_button.tooltip_text = "返回背包（Esc）"
	_enchant_done_button.focus_mode = Control.FOCUS_ALL
	_enchant_done_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.apply_bag_button(_enchant_done_button, true, 16)
	_enchant_done_button.pressed.connect(close_enchant)
	_enchant.add_child(_enchant_done_button)

	_enchant_close_button = Button.new()
	_enchant_close_button.name = "EnchantCloseButton"
	_enchant_close_button.position = Vector2(1216.0, 44.0)
	_enchant_close_button.size = Vector2(38.0, 38.0)
	_enchant_close_button.text = "✕"
	_enchant_close_button.tooltip_text = "返回背包（Esc）"
	_enchant_close_button.focus_mode = Control.FOCUS_ALL
	_enchant_close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.apply_bag_close(_enchant_close_button)
	_enchant_close_button.pressed.connect(close_enchant)
	_enchant.add_child(_enchant_close_button)
	_layout_enchant(_enchant_rows())


func _build_enchant_detail() -> void:
	_enchant_detail_icon = _icon_rect(null, ENCH_DETAIL_ICON_POS, Vector2(64.0, 64.0),
			"EnchantIcon")
	_enchant.add_child(_enchant_detail_icon)
	_enchant_empty = _make_label("◇", ENCH_DETAIL_ICON_POS + Vector2(0.0, 14.0),
			Vector2(64.0, 36.0), 28, Color("#3f5c86"), HORIZONTAL_ALIGNMENT_CENTER,
			"EnchantEmptyMark")
	_enchant.add_child(_enchant_empty)

	_enchant_detail_name = _make_label("", Vector2(ENCH_DETAIL_INFO_X, 736.0),
			Vector2(560.0, 24.0), 20, UITheme.BAG_GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT,
			"EnchantDetailName")
	_enchant_detail_meta = _make_label("", Vector2(ENCH_DETAIL_INFO_X, 760.0),
			Vector2(560.0, 20.0), 14, Color("#9fc1e6"), HORIZONTAL_ALIGNMENT_LEFT,
			"EnchantDetailMeta")
	_enchant_detail_stats = _make_label("", Vector2(ENCH_DETAIL_INFO_X, 780.0),
			Vector2(560.0, 22.0), 14, UITheme.BAG_TEXT, HORIZONTAL_ALIGNMENT_LEFT,
			"EnchantDetailStats")
	_enchant_detail_name.clip_text = true
	_enchant_detail_meta.clip_text = true
	_enchant_detail_stats.clip_text = true
	_enchant.add_child(_enchant_detail_name)
	_enchant.add_child(_enchant_detail_meta)
	_enchant.add_child(_enchant_detail_stats)

	_enchant_detail_action = _make_label("", Vector2(ENCH_DETAIL_RIGHT_X, 742.0),
			Vector2(ENCH_DETAIL_RIGHT_W, 22.0), 16, UITheme.BAG_GOLD_HI,
			HORIZONTAL_ALIGNMENT_RIGHT, "EnchantDetailAction")
	_enchant_detail_hint = _make_label("", Vector2(ENCH_DETAIL_RIGHT_X, 766.0),
			Vector2(ENCH_DETAIL_RIGHT_W, 20.0), 12, Color("#8edbe8"),
			HORIZONTAL_ALIGNMENT_RIGHT, "EnchantDetailHint")
	_enchant_detail_keys = _make_label("Esc 返回背包 · B 关闭",
			Vector2(ENCH_DETAIL_RIGHT_X, 786.0), Vector2(ENCH_DETAIL_RIGHT_W, 18.0), 11,
			Color("#6f86a8"), HORIZONTAL_ALIGNMENT_RIGHT, "EnchantDetailKeys")
	_enchant_detail_action.clip_text = true
	_enchant_detail_hint.clip_text = true
	_enchant.add_child(_enchant_detail_action)
	_enchant.add_child(_enchant_detail_hint)
	_enchant.add_child(_enchant_detail_keys)


# ── 刷新主背包 ─────────────────────────────────────────────────────────


func _refresh() -> void:
	if _canvas == null or not _root.visible:
		return
	_clear_children(_canvas)
	_buttons_by_key.clear()
	_rebuild_equip_slots()
	_rebuild_book_library()
	_rebuild_right_top()
	_rebuild_scroll_library()
	_update_bag_counts()
	_refresh_bag_selection()
	_update_bag_detail()
	_set_bag_focus_enabled(not is_enchant_open())
	if is_enchant_open():
		_refresh_enchant()
	else:
		_queue_focus(_selected_key)


func _refresh_bag_selection() -> void:
	if not _buttons_by_key.has(_selected_key):
		_selected_key = _default_bag_key()


func _rebuild_equip_slots() -> void:
	for i in SpellBook.MAX_EQUIP:
		var id := ""
		if i < SpellBook.equipped.size():
			id = SpellBook.equipped[i]
		var key := "equip:%d" % i
		var active := id != "" and i == SpellBook.active_slot
		var pos := Vector2(LEFT_INNER_X + float(i) * (EQUIP_SLOT_SIZE.x + EQUIP_SLOT_GAP), TOP_Y)
		var b := _make_item_button("EquipSlot%d" % i, pos, EQUIP_SLOT_SIZE, key, false)
		_apply_slot_styles(b, id != "", active)
		if id == "":
			b.add_child(_make_label("◇", Vector2(0.0, 12.0), Vector2(80.0, 40.0), 26,
					Color("#35537d"), HORIZONTAL_ALIGNMENT_CENTER, "EmptyMark"))
			b.add_child(_make_label("空槽", Vector2(0.0, 72.0), Vector2(80.0, 22.0), 15,
					Color("#6f86a8"), HORIZONTAL_ALIGNMENT_CENTER, "Caption"))
			b.pressed.connect(_on_empty_slot_pressed.bind(i))
		else:
			var open_book := active and not SpellBook.is_scroll(id)
			b.add_child(_icon_rect(_tex_for(id, open_book), Vector2(8.0, 4.0),
					Vector2(64.0, 64.0), "Icon"))
			var cap := _make_label(_item_name(id), Vector2(2.0, 72.0),
					Vector2(76.0, 22.0), 15, UITheme.BAG_TEXT,
					HORIZONTAL_ALIGNMENT_CENTER, "Caption")
			cap.clip_text = true
			b.add_child(cap)
			if active:
				var badge := _make_label("当前", Vector2(3.0, 1.0), Vector2(40.0, 16.0),
						12, Color("#8ff2ff"), HORIZONTAL_ALIGNMENT_LEFT, "Badge")
				badge.add_theme_constant_override("outline_size", 4)
				b.add_child(badge)
			b.pressed.connect(_on_equip_slot_pressed.bind(i))
		_canvas.add_child(b)
		_register_button(b, key, false)


func _rebuild_book_library() -> void:
	var ids := SpellBook.book_ids()
	for i in ids.size():
		var id := ids[i]
		var book: Dictionary = SpellBook.books[id]
		var active := SpellBook.active_id() == id
		var equipped := SpellBook.is_equipped(id)
		var accent := Elements.ui_color(int(book["element"]))
		var pos := _grid_pos(LEFT_INNER_X, INNER_WIDTH, GRID_Y, i, ids.size(),
				CARD_SIZE, CARD_GAP)
		var key := "book:%s" % id
		var b := _make_item_button("Book_%s" % id, pos, CARD_SIZE, key, false)
		_apply_card_styles(b, equipped, active, accent)
		b.add_child(_icon_rect(_tex_for(id, active), Vector2(17.0, 4.0),
				Vector2(64.0, 64.0), "Icon"))
		var nm := _make_label(_item_name(id), Vector2(2.0, 66.0),
				Vector2(94.0, 22.0), 15, UITheme.BAG_TEXT,
				HORIZONTAL_ALIGNMENT_CENTER, "Name")
		nm.clip_text = true
		b.add_child(nm)
		b.add_child(_make_label("%s阶 · %s" % [_tier_roman(int(book["tier"])),
				Elements.display_name(int(book["element"]))],
				Vector2(2.0, 87.0), Vector2(94.0, 18.0), 12, Color("#93abc9"),
				HORIZONTAL_ALIGNMENT_CENTER, "Meta"))
		var stars := SpellBook.star_of(id)
		b.add_child(_make_label(("%d★" % stars) if stars > 0 else "☆",
				Vector2(2.0, 104.0), Vector2(94.0, 17.0), 12,
				Color("#d9b968") if stars > 0 else Color("#3f5c86"),
				HORIZONTAL_ALIGNMENT_CENTER, "Footer"))
		_add_status_badge(b, active, equipped)
		b.pressed.connect(_on_book_pressed.bind(id))
		_canvas.add_child(b)
		_register_button(b, key, false)


func _rebuild_scroll_library() -> void:
	var ids := SpellBook.scroll_ids()
	for i in ids.size():
		var id := ids[i]
		var book: Dictionary = SpellBook.books[id]
		var blessed := SpellBook.is_blessed(id)
		var equipped := SpellBook.is_equipped(id)
		var active := SpellBook.active_id() == id
		var accent := Elements.ui_color(int(book["element"]))
		var pos := _grid_pos(RIGHT_INNER_X, INNER_WIDTH, GRID_Y, i, ids.size(),
				CARD_SIZE, CARD_GAP)
		var key := "scroll:%s" % id
		var b := _make_item_button("Scroll_%s" % id, pos, CARD_SIZE, key, false)
		_apply_card_styles(b, blessed or equipped, active, accent)
		b.add_child(_icon_rect(_tex_for(id, false), Vector2(17.0, 4.0),
				Vector2(64.0, 64.0), "Icon"))
		var nm := _make_label(_item_name(id), Vector2(2.0, 66.0),
				Vector2(94.0, 22.0), 15, UITheme.BAG_TEXT,
				HORIZONTAL_ALIGNMENT_CENTER, "Name")
		nm.clip_text = true
		b.add_child(nm)
		b.add_child(_make_label("祝福" if blessed else "普通",
				Vector2(2.0, 87.0), Vector2(94.0, 18.0), 12,
				Color("#ffd76a") if blessed else Color("#93abc9"),
				HORIZONTAL_ALIGNMENT_CENTER, "Meta"))
		var count := SpellBook.scroll_count(id)
		var attached := SpellBook.weapon_scrolls.has(id)
		var count_text := "已附" if attached and count <= 0 else "×%d" % count
		b.add_child(_make_label(count_text,
				Vector2(2.0, 104.0), Vector2(94.0, 17.0), 12, Color("#8fe7f0"),
				HORIZONTAL_ALIGNMENT_CENTER, "Footer"))
		_add_status_badge(b, active, equipped and not blessed)
		b.pressed.connect(_on_scroll_pressed.bind(id))
		_canvas.add_child(b)
		_register_button(b, key, false)
	if ids.is_empty():
		_canvas.add_child(_make_label("背包里没有卷轴了",
				Vector2(RIGHT_INNER_X, GRID_Y + 80.0), Vector2(INNER_WIDTH, 40.0), 16,
				Color("#8fa0bd"), HORIZONTAL_ALIGNMENT_CENTER, "ScrollEmptyHint"))


func _rebuild_right_top() -> void:
	var staff := _make_item_button("StaffButton", STAFF_CARD_POS, STAFF_CARD_SIZE,
			"staff", false)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		staff.add_theme_stylebox_override(st, UITheme.bag_staff(st))
	staff.add_child(_icon_rect(_tex_for(STAFF_ID), Vector2(30.0, 4.0),
			Vector2(64.0, 64.0), "Icon"))
	staff.add_child(_make_label(str(SpellBook.STAFF["name"]), Vector2(2.0, 70.0),
			Vector2(120.0, 20.0), 14, UITheme.BAG_GOLD_HI,
			HORIZONTAL_ALIGNMENT_CENTER, "Name"))
	staff.add_child(_make_label("点击附魔", Vector2(2.0, 90.0), Vector2(120.0, 18.0),
			12, Color("#8fe7f0"), HORIZONTAL_ALIGNMENT_CENTER, "Sub"))
	staff.pressed.connect(_on_staff_pressed)
	_canvas.add_child(staff)
	_register_button(staff, "staff", false)

	for i in SpellBook.WEAPON_SLOTS:
		var sid := ""
		if i < SpellBook.weapon_scrolls.size():
			sid = SpellBook.weapon_scrolls[i]
		var key := "bag_ench:%d" % i
		var pos := Vector2(MINI_SLOT_X0 + float(i) * MINI_SLOT_STEP, TOP_Y)
		var b := _make_item_button("BagEnchantSlot%d" % i, pos, MINI_SLOT_SIZE,
				key, false)
		_apply_slot_styles(b, sid != "", false)
		if sid != "":
			b.add_child(_icon_rect(_tex_for(sid, false), Vector2(26.0, 4.0),
					Vector2(64.0, 64.0), "Icon"))
			var badge := _make_label("已附", Vector2(4.0, 1.0), Vector2(44.0, 16.0),
					12, UITheme.BAG_GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, "Badge")
			badge.add_theme_constant_override("outline_size", 4)
			b.add_child(badge)
			var cap := _make_label(_item_name(sid), Vector2(2.0, 72.0),
					Vector2(112.0, 20.0), 14, UITheme.BAG_TEXT,
					HORIZONTAL_ALIGNMENT_CENTER, "Name")
			cap.clip_text = true
			b.add_child(cap)
			b.add_child(_make_label("点击调整", Vector2(2.0, 92.0), Vector2(112.0, 18.0),
					12, Color("#8fe7f0"), HORIZONTAL_ALIGNMENT_CENTER, "Sub"))
			b.pressed.connect(_on_bag_enchant_slot_pressed.bind(sid, key))
		else:
			b.add_child(_make_label("◇", Vector2(0.0, 10.0), Vector2(116.0, 48.0), 30,
					Color("#35537d"), HORIZONTAL_ALIGNMENT_CENTER, "EmptyMark"))
			b.add_child(_make_label("空槽", Vector2(2.0, 72.0), Vector2(112.0, 20.0), 14,
					Color("#6f86a8"), HORIZONTAL_ALIGNMENT_CENTER, "Name"))
			b.add_child(_make_label("点击附魔", Vector2(2.0, 92.0), Vector2(112.0, 18.0),
					12, Color("#5f7ba4"), HORIZONTAL_ALIGNMENT_CENTER, "Sub"))
			b.pressed.connect(_on_bag_enchant_slot_pressed.bind(STAFF_ID, key))
		_canvas.add_child(b)
		_register_button(b, key, false)


func _update_bag_counts() -> void:
	var equipped := 0
	for id in SpellBook.equipped:
		if id != "":
			equipped += 1
	_equip_count.text = "已装 %d / %d" % [equipped, SpellBook.MAX_EQUIP]
	_equip_count.add_theme_color_override("font_color",
			Color("#ffd06a") if equipped >= SpellBook.MAX_EQUIP else Color("#d8c28a"))
	_book_count.text = "%d 本" % SpellBook.book_ids().size()

	var attached := _weapon_filled_count()
	_enchant_count.text = "已附 %d / %d" % [attached, SpellBook.WEAPON_SLOTS]
	_enchant_count.add_theme_color_override("font_color",
			Color("#ffd06a") if attached >= SpellBook.WEAPON_SLOTS else Color("#d8c28a"))
	_scroll_count.text = "%d 种" % SpellBook.scroll_ids().size()


# ── 刷新武器附魔 ───────────────────────────────────────────────────────


func _enchant_slots_ready() -> bool:
	return _enchant_canvas != null and _enchant_list_canvas != null


func _refresh_enchant() -> void:
	if not _enchant_slots_ready():
		return
	var avail := _available_blessed_ids()
	var rows := _enchant_rows()
	_layout_enchant(rows)
	var top := _enchant_panel_rect(rows).position.y
	_clear_children(_enchant_canvas)
	_clear_children(_enchant_list_canvas)
	_enchant_buttons_by_key.clear()
	var filled := 0
	for i in SpellBook.WEAPON_SLOTS:
		var sid := ""
		if i < SpellBook.weapon_scrolls.size():
			sid = SpellBook.weapon_scrolls[i]
		if sid != "":
			filled += 1
		var key := "ench_slot:%d" % i
		var pos := Vector2(ENCH_SLOT_X0 + float(i) * ENCH_SLOT_STEP, top + 132.0)
		var b := _make_item_button("EnchantSlot%d" % i, pos, ENCH_SLOT_SIZE, key, true)
		_apply_slot_styles(b, sid != "", false)
		if sid != "":
			b.add_child(_icon_rect(_tex_for(sid, false), Vector2(38.0, 20.0),
					Vector2(64.0, 64.0), "Icon"))
			var badge := _make_label("已附", Vector2(6.0, 4.0), Vector2(40.0, 16.0),
					12, UITheme.BAG_GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, "Badge")
			badge.add_theme_constant_override("outline_size", 4)
			b.add_child(badge)
			b.pressed.connect(_on_enchant_slot_pressed.bind(i))
			_enchant_canvas.add_child(_make_label(_item_name(sid),
					Vector2(pos.x, top + 274.0), Vector2(ENCH_SLOT_SIZE.x, 20.0),
					14, Color("#ffe4a0"), HORIZONTAL_ALIGNMENT_CENTER,
					"EnchantSlotLabel%d" % i))
		else:
			b.add_child(_make_label("◇", Vector2(0.0, 24.0), Vector2(140.0, 62.0), 42,
					Color("#2f4d77"), HORIZONTAL_ALIGNMENT_CENTER, "EmptyMark"))
			b.add_child(_make_label("空槽", Vector2(0.0, 92.0), Vector2(140.0, 24.0), 15,
					Color("#6f86a8"), HORIZONTAL_ALIGNMENT_CENTER, "EmptyText"))
			b.pressed.connect(_on_enchant_slot_pressed.bind(i))
			_enchant_canvas.add_child(_make_label("空槽位",
					Vector2(pos.x, top + 274.0), Vector2(ENCH_SLOT_SIZE.x, 20.0),
					14, Color("#6f86a8"), HORIZONTAL_ALIGNMENT_CENTER,
					"EnchantSlotLabel%d" % i))
		_enchant_canvas.add_child(b)
		_register_button(b, key, true)

	var slots_full := filled >= SpellBook.WEAPON_SLOTS
	var grid_y := top + 330.0
	for i in avail.size():
		var id: String = avail[i]
		var book: Dictionary = SpellBook.books[id]
		var accent := Elements.ui_color(int(book["element"]))
		var pos := _grid_pos(ENCH_GRID_X, ENCH_GRID_W, grid_y, i, avail.size(),
				ENCH_CELL_SIZE, ENCH_CELL_GAP)
		var key := "ench_scroll:%s" % id
		var b := _make_item_button("EnchantScroll_%s" % id, pos, ENCH_CELL_SIZE, key, true)
		_apply_card_styles(b, true, false, accent)
		b.add_child(_icon_rect(_tex_for(id, false), Vector2(10.0, 24.0),
				Vector2(64.0, 64.0), "Icon"))
		var nm := _make_label(_item_name(id), Vector2(80.0, 12.0), Vector2(90.0, 24.0),
				16, UITheme.BAG_TEXT, HORIZONTAL_ALIGNMENT_LEFT, "Name")
		nm.clip_text = true
		b.add_child(nm)
		var count := SpellBook.scroll_count(id)
		var attached := SpellBook.weapon_scrolls.has(id)
		var out_of_stock := attached and count <= 0
		var count_text := "已附" if out_of_stock else "×%d" % count
		var meta := _make_label("祝福 · %s" % count_text,
				Vector2(80.0, 38.0), Vector2(90.0, 20.0), 12, Color("#93abc9"),
				HORIZONTAL_ALIGNMENT_LEFT, "Meta")
		meta.clip_text = true
		b.add_child(meta)
		var action_text := "已附" if out_of_stock \
				else ("槽位已满" if slots_full else "点击附魔")
		var action_color := Color("#ffd06a") if out_of_stock or slots_full \
				else Color("#8fe7f0")
		b.add_child(_make_label(action_text, Vector2(80.0, 62.0), Vector2(90.0, 20.0), 13,
				action_color, HORIZONTAL_ALIGNMENT_LEFT, "Action"))
		b.pressed.connect(_on_enchant_scroll_pressed.bind(id))
		_enchant_list_canvas.add_child(b)
		_register_button(b, key, true)
	if avail.is_empty():
		_enchant_list_canvas.add_child(_make_label(
				"没有可附魔的祝福卷轴，去落叶镇魔法铺祝福",
				Vector2(ENCH_GRID_X, grid_y + 31.0), Vector2(ENCH_GRID_W, 60.0), 16,
				Color("#c9b682"), HORIZONTAL_ALIGNMENT_CENTER, "EnchantEmptyHint"))

	_enchant_slot_count.text = "已附 %d / %d" % [filled, SpellBook.WEAPON_SLOTS]
	if slots_full:
		_enchant_slot_count.text += " · 已满"
	_enchant_slot_count.add_theme_color_override("font_color",
			Color("#ffd06a") if slots_full else Color("#d8c28a"))
	var pips: Array[String] = []
	for i in SpellBook.WEAPON_SLOTS:
		var occupied := i < SpellBook.weapon_scrolls.size() \
				and SpellBook.weapon_scrolls[i] != ""
		pips.append("◆" if occupied else "◇")
	_enchant_pips.text = " ".join(pips)
	_enchant_pips.add_theme_color_override("font_color",
			Color("#8ff2ff") if filled > 0 else Color("#6f86a8"))
	_enchant_avail_count.text = "%d 种" % avail.size()

	if not _enchant_key_exists(_enchant_selected_key):
		_enchant_selected_key = _default_enchant_key()
	_update_enchant_detail()
	if not _focus_queued:
		_queue_focus(_enchant_selected_key, true)


func _available_blessed_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in SpellBook.scroll_ids():
		if SpellBook.is_blessed(id):
			ids.append(id)
	return ids


func _enchant_rows() -> int:
	var ids := _available_blessed_ids()
	for sid in SpellBook.weapon_scrolls:
		if sid != "" and not ids.has(sid):
			ids.append(sid)
	return clampi(int(ceil(float(ids.size()) / float(GRID_COLS))), 1, 3)


func _enchant_panel_rect(rows: int) -> Rect2:
	var h := 474.0 + 122.0 * float(rows)
	return Rect2(280.0, 450.0 - h * 0.5, 1040.0, h)


func _layout_enchant(rows: int) -> void:
	var top := _enchant_panel_rect(rows).position.y
	if _enchant_art != null:
		_enchant_art.enchant_rows = rows
		_enchant_art.queue_redraw()
	_enchant_title_label.position.y = top + 12.0
	_enchant_subtitle.position.y = top + 54.0
	_enchant_notice_box.position.y = top + 78.0
	_enchant_staff_title.position.y = top + 108.0
	_enchant_slots_title.position.y = top + 108.0
	_enchant_slot_count.position.y = top + 108.0
	_enchant_staff_panel.position.y = top + 132.0
	_enchant_info_panel.position.y = top + 132.0
	_enchant_list_title.position.y = top + 300.0
	_enchant_avail_count.position.y = top + 300.0
	var detail_y := top + 334.0 + 122.0 * float(rows)
	_enchant_detail_icon.position = Vector2(ENCH_DETAIL_ICON_POS.x, detail_y + 9.0)
	_enchant_empty.position = Vector2(ENCH_DETAIL_ICON_POS.x, detail_y + 23.0)
	_enchant_detail_name.position.y = detail_y + 6.0
	_enchant_detail_meta.position.y = detail_y + 30.0
	_enchant_detail_stats.position.y = detail_y + 50.0
	_enchant_detail_action.position.y = detail_y + 12.0
	_enchant_detail_hint.position.y = detail_y + 36.0
	_enchant_detail_keys.position.y = detail_y + 56.0
	_enchant_done_button.position.y = detail_y + 92.0
	_enchant_close_button.position.y = top + 14.0


# ── 选中与详情 ─────────────────────────────────────────────────────────


func _default_bag_key() -> String:
	var active := SpellBook.active_id()
	if active != "":
		for i in SpellBook.equipped.size():
			if SpellBook.equipped[i] == active:
				return "equip:%d" % i
	for i in SpellBook.equipped.size():
		if SpellBook.equipped[i] != "":
			return "equip:%d" % i
	var books := SpellBook.book_ids()
	if not books.is_empty():
		return "book:%s" % books[0]
	var scrolls := SpellBook.scroll_ids()
	if not scrolls.is_empty():
		return "scroll:%s" % scrolls[0]
	return "staff"


func _id_for_bag_key(key: String) -> String:
	if key == "staff":
		return STAFF_ID
	if key.begins_with("book:") or key.begins_with("scroll:"):
		return key.get_slice(":", 1)
	if key.begins_with("equip:"):
		var i := int(key.get_slice(":", 1))
		if i >= 0 and i < SpellBook.equipped.size() and SpellBook.equipped[i] != "":
			return SpellBook.equipped[i]
		return EMPTY_ID
	if key.begins_with("bag_ench:"):
		var j := int(key.get_slice(":", 1))
		if j >= 0 and j < SpellBook.weapon_scrolls.size() \
				and SpellBook.weapon_scrolls[j] != "":
			return SpellBook.weapon_scrolls[j]
		return EMPTY_ID
	return EMPTY_ID


func _default_enchant_key() -> String:
	for i in SpellBook.weapon_scrolls.size():
		if SpellBook.weapon_scrolls[i] != "":
			return "ench_slot:%d" % i
	for id in SpellBook.scroll_ids():
		if SpellBook.is_blessed(id):
			return "ench_scroll:%s" % id
	return "staff"


func _id_for_enchant_key(key: String) -> String:
	if key == "staff":
		return STAFF_ID
	if key.begins_with("ench_slot:"):
		var i := int(key.get_slice(":", 1))
		if i >= 0 and i < SpellBook.weapon_scrolls.size() \
				and SpellBook.weapon_scrolls[i] != "":
			return SpellBook.weapon_scrolls[i]
		return EMPTY_ID
	if key.begins_with("ench_scroll:"):
		return key.get_slice(":", 1)
	return EMPTY_ID


func _enchant_key_exists(key: String) -> bool:
	if key == "staff":
		return true
	return _enchant_buttons_by_key.has(key)


func _resolve_enchant_selection(focus_id: String) -> void:
	if focus_id == STAFF_ID:
		_enchant_selected_key = "staff"
		return
	if focus_id != "" and SpellBook.books.has(focus_id):
		var slot := SpellBook.weapon_scrolls.find(focus_id)
		if slot >= 0:
			_enchant_selected_key = "ench_slot:%d" % slot
			return
		if SpellBook.is_blessed(focus_id) and SpellBook.scroll_count(focus_id) > 0:
			_enchant_selected_key = "ench_scroll:%s" % focus_id
			return
	_enchant_selected_key = _default_enchant_key()


func _on_button_hover(key: String, in_enchant: bool) -> void:
	if in_enchant:
		_enchant_selected_key = key
		_update_enchant_detail()
	else:
		_selected_key = key
		_update_bag_detail()


func _update_bag_detail() -> void:
	if _detail_name == null:
		return
	var id := _id_for_bag_key(_selected_key)
	var data := _detail_for(id, _selected_key, false)
	_apply_detail(_detail_icon, _detail_empty, _detail_name, _detail_meta,
			_detail_stats, _detail_action, _detail_hint, _detail_keys, data)


func _update_enchant_detail() -> void:
	if _enchant_detail_name == null:
		return
	var id := _id_for_enchant_key(_enchant_selected_key)
	var data := _detail_for(id, _enchant_selected_key, true)
	_apply_detail(_enchant_detail_icon, _enchant_empty, _enchant_detail_name,
			_enchant_detail_meta, _enchant_detail_stats, _enchant_detail_action,
			_enchant_detail_hint, _enchant_detail_keys, data)


func _apply_detail(icon: TextureRect, empty_mark: Label, name_label: Label,
		meta_label: Label, stats_label: Label, action_label: Label,
		hint_label: Label, keys_label: Label, data: Dictionary) -> void:
	var tex := data.get("tex") as Texture2D
	icon.texture = tex
	icon.visible = tex != null
	empty_mark.visible = tex == null
	name_label.text = str(data.get("name", ""))
	meta_label.text = str(data.get("meta", ""))
	stats_label.text = str(data.get("stats", ""))
	action_label.text = str(data.get("action", ""))
	hint_label.text = str(data.get("hint", ""))
	keys_label.text = "Esc 返回背包 · B 关闭" if keys_label == _enchant_detail_keys \
			else "Esc 逐层返回 · B 关闭"


func _detail_for(id: String, key: String, in_enchant: bool) -> Dictionary:
	if id == STAFF_ID:
		return _staff_detail(in_enchant)
	if id == "" or id == EMPTY_ID:
		if key.begins_with("bag_ench:"):
			return {
				"name": "法杖附魔空槽位",
				"meta": "法器槽位 · 祝福卷轴附在法杖上",
				"stats": "点击这里或法杖进入武器附魔",
				"action": "点击打开武器附魔",
				"hint": "附在法杖上的祝福卷轴不消耗",
				"tex": null,
			}
		return _empty_detail(in_enchant)
	if not SpellBook.books.has(id):
		return {"name": "未知", "meta": "", "stats": "", "action": "", "hint": "",
				"tex": null}
	var book: Dictionary = SpellBook.books[id]
	var is_scroll := SpellBook.is_scroll(id)
	var tier := _tier_roman(int(book["tier"]))
	var elem := Elements.display_name(int(book["element"]))
	var arch := _arch_name(int(book["arch"]))
	var count := SpellBook.scroll_count(id)
	var attached := SpellBook.weapon_scrolls.has(id)
	var meta := ""
	if is_scroll:
		var kind_text := "祝福卷轴" if SpellBook.is_blessed(id) else "普通卷轴"
		meta = "%s · 等级 %s · %s属性 · %s" % [kind_text, tier, elem, arch]
		if attached:
			meta += " · 已附"
			if count > 0:
				meta += " · 余 ×%d" % count
		else:
			meta += " · 剩余 ×%d" % count
		if SpellBook.is_equipped(id):
			meta += " · 当前" if SpellBook.active_id() == id else " · 已装"
	else:
		meta = "魔法书 · 等级 %s · %s属性 · %s · %d★" % [
				tier, elem, arch, SpellBook.star_of(id)]
		if SpellBook.is_equipped(id):
			meta += " · 当前出战" if SpellBook.active_id() == id else " · 已装"
	var stats := _effect_text(id)
	var action := ""
	var hint := ""
	if in_enchant:
		if is_scroll:
			if key.begins_with("ench_slot:"):
				action = "点击拔下回背包"
				hint = "已附在法杖上，不消耗"
			elif key.begins_with("ench_scroll:"):
				action = "槽位已满，先拔下一张" if _weapon_full() 						else "点击附到法杖上"
				hint = _usage_hint(id)
			else:
				action = "点击附到法杖上"
				hint = _usage_hint(id)
		else:
			action = "点击书库物品装备"
			hint = _usage_hint(id)
	else:
		if is_scroll:
			if SpellBook.is_blessed(id):
				if key.begins_with("bag_ench:"):
					action = "已附在法杖上 · 点击调整"
				elif count > 0:
					action = "点击进入武器附魔"
				else:
					action = "已附在法杖上 · 点击法杖调整"
			elif key.begins_with("equip:"):
				action = "点击卸下"
			elif SpellBook.is_equipped(id):
				action = "已装 · 点上方槽位卸下"
			elif _equip_full():
				action = "出战栏已满，先卸下一件"
			else:
				action = "点击装进出战栏（不消耗）"
		else:
			if key.begins_with("equip:"):
				action = "点击卸下"
			elif SpellBook.is_equipped(id):
				action = "已装 · 点上方槽位卸下"
			elif _equip_full():
				action = "出战栏已满，先卸下一件"
			else:
				action = "点击装备"
		hint = _usage_hint(id)
	var open_book := (not is_scroll) and SpellBook.active_id() == id
	return {
		"name": _item_name(id), "meta": meta, "stats": stats,
		"action": action, "hint": hint, "tex": _tex_for(id, open_book),
	}


func _staff_detail(in_enchant: bool) -> Dictionary:
	var names: Array[String] = []
	for sid in SpellBook.weapon_scrolls:
		if sid != "":
			names.append(_item_name(sid))
	var attached := "、".join(names) if not names.is_empty() else "尚未附魔"
	var meta := "法器 · 可附 %d 个祝福卷轴 · 已附 %d / %d" % [
			SpellBook.WEAPON_SLOTS, names.size(), SpellBook.WEAPON_SLOTS]
	var stats := "%s　当前：%s" % [str(SpellBook.STAFF["desc"]), attached]
	var action := "点击打开武器附魔"
	var hint := "附在法杖上的卷轴不消耗"
	if in_enchant:
		if _available_blessed_count() > 0:
			action = "点击下方祝福卷轴附上"
		else:
			action = "没有可附魔的祝福卷轴"
			hint = "去落叶镇魔法铺祝福"
	return {
		"name": str(SpellBook.STAFF["name"]), "meta": meta, "stats": stats,
		"action": action, "hint": hint, "tex": _tex_for(STAFF_ID),
	}


func _empty_detail(in_enchant: bool) -> Dictionary:
	if in_enchant:
		var avail := _available_blessed_count()
		if avail == 0:
			return {
				"name": "空槽位",
				"meta": "法杖槽位 · 没有可附魔的祝福卷轴",
				"stats": "先去落叶镇魔法铺祝福卷轴",
				"action": "没有可附魔的祝福卷轴",
				"hint": "去落叶镇魔法铺祝福",
				"tex": null,
			}
		return {
			"name": "空槽位",
			"meta": "法杖槽位 · 祝福卷轴附在这里持续生效",
			"stats": "有 %d 种祝福卷轴可用 · 点下方卷轴附上" % avail,
			"action": "点击下方祝福卷轴附上",
			"hint": "点已附槽位可拔下，卷轴回背包",
			"tex": null,
		}
	return {
		"name": "空槽位",
		"meta": "出战栏空槽位",
		"stats": "点击书库里的书或卷轴库里的普通卷轴装备",
		"action": "点击下方物品装备",
		"hint": "点上方出战槽卸下",
		"tex": null,
	}


# ── 真实数值文案 ───────────────────────────────────────────────────────


func _effect_text(id: String) -> String:
	var b: Dictionary = SpellBook.books[id]
	var arch := int(b["arch"])
	var parts: Array[String] = []
	if SpellBook.is_passive(id):
		parts.append("被动")
		if SpellBook.is_scroll(id):
			if SpellBook.is_blessed(id):
				parts.append("附魔期间生效")
			else:
				parts.append("使用后永久生效")
		if SpellBook.BUFFS.has(id):
			var row: Array = SpellBook.BUFFS[id]
			var kind := str(row[0])
			var base := float(row[1]) * 100.0
			if SpellBook.is_scroll(id):
				parts.append("%s +%s%%" % [_buff_label(kind), _fmt_num(base)])
			else:
				var stars := SpellBook.star_of(id)
				var total := base * float(stars + 1)
				parts.append("%s +%s%%（%d★）" % [_buff_label(kind),
						_fmt_num(total), stars])
		else:
			parts.append("无主动威力/冷却")
		var side_p := SpellBook.side_of(id)
		if not is_zero_approx(side_p) and str(b["side_stat"]) != "":
			parts.append("副作用：%s %s" % [_stat_label(str(b["side_stat"])),
					_fmt_signed(side_p)])
		return " · ".join(parts)
	var power := SpellBook.power_of(id)
	var cooldown := float(b["cooldown"])
	if arch == SpellBook.Arch.AURA:
		parts.append("威力 %s/秒 · 持续领域 %d 秒" % [_fmt_num(power),
				int(SpellBook.FIELD_DURATION)])
	elif arch == SpellBook.Arch.SLOW_FIELD:
		parts.append("减速领域 %d 秒" % int(SpellBook.FIELD_DURATION))
	else:
		parts.append("威力 %s" % _fmt_num(power))
		parts.append("冷却 %.1fs" % cooldown)
	if arch == SpellBook.Arch.SHIELD:
		parts.append("回复量 = 威力 ×0.5")
	var side := SpellBook.side_of(id)
	if not is_zero_approx(side) and str(b["side_stat"]) != "":
		parts.append("副作用：%s %s" % [_stat_label(str(b["side_stat"])),
				_fmt_signed(side)])
	return " · ".join(parts)


func _usage_hint(id: String) -> String:
	var forest := _is_forest_controls()
	if SpellBook.is_scroll(id):
		if SpellBook.is_blessed(id):
			return "附在法杖上不消耗"
		if forest:
			return "森林控制：卷轴不单独绑键"
		if HeroStats.has_melee():
			return "近战主角：卷轴不单独绑键"
		return "轮到出战位按 K 施放"
	if forest:
		return "森林控制：法书未绑键"
	if SpellBook.is_passive(id):
		return "被动生效 · 装入出战栏"
	if not SpellBook.is_equipped(id):
		return "装入出战栏后按 E 施放"
	if SpellBook.active_id() == id:
		return "当前出战 · 按 E 施放"
	return "轮到该格时按 E 施放"


func _is_forest_controls() -> bool:
	if Dimensions.current_id == Dimensions.DEFAULT_ID and not HeroStats.active():
		return true
	return TempleProgress.in_temple and TempleProgress.source_dimension == "forest"


func _buff_label(kind: String) -> String:
	match kind:
		"speed":
			return "移动速度"
		"health":
			return "生命上限"
		"mana":
			return "法力上限"
		"xp":
			return "经验获取"
		"sanity", "temperature", "humidity":
			return "%s回复" % _stat_label(kind)
	return kind


func _stat_label(kind: String) -> String:
	match kind:
		"temperature":
			return "温度"
		"humidity":
			return "湿度"
		"sanity":
			return "精神"
	return kind


func _arch_name(arch_id: int) -> String:
	match arch_id:
		SpellBook.Arch.PROJECTILE:
			return "弹道法术"
		SpellBook.Arch.NOVA:
			return "范围爆发"
		SpellBook.Arch.GLOBAL_BURST:
			return "全场爆发"
		SpellBook.Arch.AURA:
			return "持续领域"
		SpellBook.Arch.SLOW_FIELD:
			return "减速领域"
		SpellBook.Arch.SHIELD:
			return "护盾回复"
		SpellBook.Arch.STAT_BUFF:
			return "被动增益"
		SpellBook.Arch.ON_KILL:
			return "击杀触发"
		SpellBook.Arch.MULTI_MOD:
			return "法术强化"
	return "法术"


func _tier_roman(tier: int) -> String:
	match tier:
		1:
			return "I"
		2:
			return "II"
		3:
			return "III"
	return str(tier)


func _fmt_num(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return str(int(roundf(v)))
	return "%.1f" % v


func _fmt_signed(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return "%+d" % int(roundf(v))
	return "%+.1f" % v


# ── 点击交互 ───────────────────────────────────────────────────────────


func _on_book_pressed(id: String) -> void:
	_selected_key = "book:%s" % id
	if SpellBook.is_equipped(id):
		_update_bag_detail()
		return
	var slot := _first_empty_equip_slot()
	if slot < 0:
		_show_bag_notice(_equip_full_notice())
		_update_bag_detail()
		return
	SpellBook.equip(slot, id)
	_clear_bag_notice()
	_queue_focus(_selected_key)


func _on_scroll_pressed(id: String) -> void:
	_selected_key = "scroll:%s" % id
	if SpellBook.is_blessed(id):
		_enchant_return_key = _selected_key
		open_enchant(id)
		return
	if SpellBook.is_equipped(id):
		_update_bag_detail()
		return
	if SpellBook.equip_scroll(id):
		_clear_bag_notice()
		_queue_focus(_selected_key)
	else:
		_show_bag_notice(_equip_full_notice() if _equip_full()
				else "！无法把这张卷轴装进出战栏")
		_update_bag_detail()


func _on_equip_slot_pressed(slot: int) -> void:
	var id := ""
	if slot >= 0 and slot < SpellBook.equipped.size():
		id = SpellBook.equipped[slot]
	if id == "":
		_selected_key = "equip:%d" % slot
		_update_bag_detail()
		return
	_selected_key = ("scroll:%s" % id) if SpellBook.is_scroll(id) else "book:%s" % id
	SpellBook.unequip(slot)
	_clear_bag_notice()
	_queue_focus(_selected_key)


func _on_empty_slot_pressed(slot: int) -> void:
	_selected_key = "equip:%d" % slot
	_update_bag_detail()


func _on_staff_pressed() -> void:
	_selected_key = "staff"
	_update_bag_detail()
	_enchant_return_key = "staff"
	open_enchant(STAFF_ID)


func _on_bag_enchant_slot_pressed(id: String, key: String) -> void:
	_selected_key = key
	_update_bag_detail()
	_enchant_return_key = key
	open_enchant(id)


func _on_enchant_slot_pressed(slot: int) -> void:
	var sid := ""
	if slot >= 0 and slot < SpellBook.weapon_scrolls.size():
		sid = SpellBook.weapon_scrolls[slot]
	if sid == "":
		_enchant_selected_key = "ench_slot:%d" % slot
		_update_enchant_detail()
		return
	_enchant_selected_key = "ench_scroll:%s" % sid
	if SpellBook.detach_scroll(slot):
		_clear_enchant_notice()
		_queue_focus(_enchant_selected_key, true)


func _on_enchant_scroll_pressed(id: String) -> void:
	_enchant_selected_key = "ench_scroll:%s" % id
	var slot := SpellBook.weapon_scrolls.find("")
	if slot < 0:
		_show_enchant_notice(_weapon_full_notice())
		_update_enchant_detail()
		return
	_enchant_selected_key = "ench_slot:%d" % slot
	if SpellBook.attach_scroll(id, slot):
		_clear_enchant_notice()
		_queue_focus(_enchant_selected_key, true)
	else:
		_enchant_selected_key = "ench_scroll:%s" % id
		var already := SpellBook.weapon_scrolls.has(id) and SpellBook.scroll_count(id) <= 0
		_show_enchant_notice("！这张卷轴已附在法杖上" if already \
				else "！无法把这张卷轴附到法杖上")
		_update_enchant_detail()


func _equip_full_notice() -> String:
	return "！出战栏已满（%d/%d）—— 先点上方槽位卸下一项" % [
			SpellBook.MAX_EQUIP, SpellBook.MAX_EQUIP]


func _weapon_full_notice() -> String:
	return "！法杖槽位已满（%d/%d）—— 先点上方槽位拔下一张" % [
			SpellBook.WEAPON_SLOTS, SpellBook.WEAPON_SLOTS]


func _equip_full() -> bool:
	return _first_empty_equip_slot() < 0


func _first_empty_equip_slot() -> int:
	for i in SpellBook.equipped.size():
		if SpellBook.equipped[i] == "":
			return i
	return -1


func _weapon_filled_count() -> int:
	var n := 0
	for sid in SpellBook.weapon_scrolls:
		if sid != "":
			n += 1
	return n


func _weapon_full() -> bool:
	return _weapon_filled_count() >= SpellBook.WEAPON_SLOTS


func _available_blessed_count() -> int:
	return _available_blessed_ids().size()


# ── 提示与反馈 ─────────────────────────────────────────────────────────


func _show_bag_notice(message: String) -> void:
	if _notice_tween != null and _notice_tween.is_valid():
		_notice_tween.kill()
	_notice_tween = _present_notice(_notice_box, _notice, message)


func _clear_bag_notice() -> void:
	if _notice_tween != null and _notice_tween.is_valid():
		_notice_tween.kill()
	if _notice != null:
		_notice.text = ""
	if _notice_box != null:
		_notice_box.visible = false
		_notice_box.modulate = Color.WHITE


func _show_enchant_notice(message: String) -> void:
	if _enchant_notice_tween != null and _enchant_notice_tween.is_valid():
		_enchant_notice_tween.kill()
	_enchant_notice_tween = _present_notice(_enchant_notice_box, _enchant_notice,
			message)


func _clear_enchant_notice() -> void:
	if _enchant_notice_tween != null and _enchant_notice_tween.is_valid():
		_enchant_notice_tween.kill()
	if _enchant_notice != null:
		_enchant_notice.text = ""
	if _enchant_notice_box != null:
		_enchant_notice_box.visible = false
		_enchant_notice_box.modulate = Color.WHITE


func _present_notice(box: Panel, label: Label, message: String) -> Tween:
	label.text = message
	box.visible = true
	box.modulate = Color(1.35, 0.82, 0.68, 1.0)
	var tween := create_tween()
	tween.tween_property(box, "modulate", Color.WHITE, 0.22)
	tween.tween_interval(2.6)
	tween.tween_property(box, "modulate:a", 0.0, 0.35)
	tween.tween_callback(func() -> void: box.visible = false)
	return tween


# ── 小工具 ─────────────────────────────────────────────────────────────


func _set_full_rect(control: Control) -> void:
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 1.0
	control.anchor_bottom = 1.0
	control.offset_left = 0.0
	control.offset_top = 0.0
	control.offset_right = 0.0
	control.offset_bottom = 0.0


func _make_label(text: String, at: Vector2, box: Vector2, font_size: int,
		color: Color, align: int, node_name: String = "") -> Label:
	var l := Label.new()
	if node_name != "":
		l.name = node_name
	l.text = text
	l.position = at
	l.size = box
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.12))
	l.add_theme_constant_override("outline_size", 3 if font_size <= 16 else 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _icon_rect(texture: Texture2D, at: Vector2, size_px: Vector2,
		node_name: String) -> TextureRect:
	var t := TextureRect.new()
	t.name = node_name
	# 先固定缩放模式，再赋纹理与尺寸，避免原生大图把控件撑大盖住文字。
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sz := Vector2(clampf(size_px.x, 1.0, 64.0), clampf(size_px.y, 1.0, 64.0))
	t.texture = texture
	t.position = Vector2(clampf(at.x, 0.0, 1600.0 - sz.x), clampf(at.y, 0.0, 900.0 - sz.y))
	t.size = sz
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _make_item_button(node_name: String, at: Vector2, size_px: Vector2,
		key: String, in_enchant: bool) -> Button:
	var b := Button.new()
	b.name = node_name
	b.position = at
	b.size = size_px
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.set_meta("item_key", key)
	b.mouse_entered.connect(_on_button_hover.bind(key, in_enchant))
	b.focus_entered.connect(_on_button_hover.bind(key, in_enchant))
	return b


func _apply_card_styles(b: Button, marked: bool, current: bool, accent: Color) -> void:
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, UITheme.bag_card(st, marked, accent, current))


func _apply_slot_styles(b: Button, marked: bool, current: bool) -> void:
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, UITheme.bag_slot(st, marked, current))


func _add_status_badge(b: Button, active: bool, equipped: bool) -> void:
	if active or equipped:
		var text := "当前" if active else "已装"
		var color := Color("#8ff2ff") if active else Color("#ffe08a")
		var badge := _make_label(text, Vector2(52.0, 1.0), Vector2(42.0, 16.0), 12,
				color, HORIZONTAL_ALIGNMENT_RIGHT, "Badge")
		badge.add_theme_constant_override("outline_size", 4)
		b.add_child(badge)


func _register_button(b: Button, key: String, in_enchant: bool) -> void:
	if in_enchant:
		_enchant_buttons_by_key[key] = b
	else:
		_buttons_by_key[key] = b


func _set_bag_focus_enabled(enabled: bool) -> void:
	if _bag_layer == null:
		return
	_bag_layer.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED if enabled \
			else Control.FOCUS_BEHAVIOR_DISABLED
	for node in _bag_layer.find_children("*", "Button", true, false):
		var b := node as Button
		if b != null:
			b.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE


func _grid_pos(base_x: float, width: float, base_y: float, index: int, total: int,
		cell: Vector2, gap: Vector2) -> Vector2:
	var row := int(floor(float(index) / float(GRID_COLS)))
	var col := index % GRID_COLS
	var in_row := mini(GRID_COLS, total - row * GRID_COLS)
	var row_w := float(in_row) * cell.x + float(in_row - 1) * gap.x
	var start_x := base_x + (width - row_w) * 0.5
	return Vector2(start_x + float(col) * (cell.x + gap.x),
			base_y + float(row) * (cell.y + gap.y))


func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _queue_focus(key: String, in_enchant: bool = false) -> void:
	_focus_after_refresh = key
	_focus_in_enchant = in_enchant
	if not _focus_queued:
		_focus_queued = true
		_apply_pending_focus.call_deferred()


func _apply_pending_focus() -> void:
	var key := _focus_after_refresh
	var in_enchant := _focus_in_enchant
	_focus_after_refresh = ""
	_focus_in_enchant = false
	_focus_queued = false
	if key == "":
		return
	if in_enchant:
		if not is_enchant_open():
			return
		var b := _enchant_buttons_by_key.get(key) as Button
		if b == null or not is_instance_valid(b) or not b.is_inside_tree():
			b = null
			for node in _enchant_buttons_by_key.values():
				var cand := node as Button
				if cand != null and is_instance_valid(cand) and cand.is_inside_tree():
					b = cand
					break
			if b == null:
				b = _enchant_done_button
		if b != null and is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()
	else:
		if not is_modal_open() or is_enchant_open():
			return
		var b := _buttons_by_key.get(key) as Button
		if b != null and is_instance_valid(b) and b.is_inside_tree():
			b.grab_focus()


func _item_name(id: String) -> String:
	if id == STAFF_ID:
		return str(SpellBook.STAFF["name"])
	if id == "" or id == EMPTY_ID:
		return "空槽位"
	if SpellBook.books.has(id):
		return str(SpellBook.books[id]["name"])
	return id


func _tex_for(id: String, open_book: bool = false) -> Texture2D:
	if id == "" or id == EMPTY_ID:
		return null
	if id == STAFF_ID:
		return _cached_tex(STAFF_TEX_PATH)
	var path := ""
	if SpellBook.is_scroll(id):
		path = SCROLL_TEX_DIR + id + ".png"
		if not ResourceLoader.exists(path):
			path = "res://assets/ui/icons/scroll/scroll_%s.png" % (
					"blessed" if SpellBook.is_blessed(id) else "normal")
	else:
		path = BOOK_TEX_DIR + ("open/" if open_book else "") + id + ".png"
		if not ResourceLoader.exists(path):
			path = "res://assets/ui/icons/book/book_%s.png" % (
					"open" if open_book else "closed")
	return _cached_tex(path)


func _cached_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var tex := load(path) as Texture2D
	_tex_cache[path] = tex
	return tex
