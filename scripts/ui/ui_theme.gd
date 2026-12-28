class_name UITheme
extends RefCounted
## 统一加载 assets/ui/ 下的 UI Kit，返回 9-slice 样式。

const ROOT := "res://assets/ui"

## 背包 / 武器附魔的深蓝夜空配色（与战斗 HUD 的星盘同源）。
const BAG_NAVY := Color("0b1730")
const BAG_NAVY_DEEP := Color("071023")
const BAG_NAVY_LIFT := Color("14294c")
const BAG_LINE := Color("2a456f")
const BAG_BRASS := Color("9b7036")
const BAG_BRASS_LIGHT := Color("c99a4e")
const BAG_GOLD := Color("e8c878")
const BAG_GOLD_HI := Color("ffe39a")
const BAG_CYAN := Color("3fd3e6")
const BAG_CYAN_HI := Color("8ff2ff")
const BAG_TEXT := Color("f2e8d8")
const BAG_MUTED := Color("8fa0bd")

static func tex(rel: String) -> Texture2D:
	return load(ROOT + "/" + rel) as Texture2D

static func style(rel: String, margin: int = 24, content: int = 8) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = tex(rel)
	s.set_texture_margin_all(margin)
	s.set_content_margin_all(content)
	return s

static func panel(kind: String) -> StyleBoxTexture:
	match kind:
		"shop":
			return style("kit/panel_shop.png", 32, 22)
		"dialogue":
			return style("kit/panel_dialogue.png", 32, 20)
		"enchant":
			return style("kit/enchant.png", 32, 20)
		"tooltip":
			return style("kit/tooltip.png", 16, 10)
		"card":
			return style("cards/card_frame.png", 24, 14)
		"hero":
			return style("cards/hero_frame.png", 24, 14)
		_:
			return style("kit/panel_small.png", 32, 18)

static func apply_panel(control: Control, kind: String = "small") -> void:
	control.add_theme_stylebox_override("panel", panel(kind))

static func button(kind: String, state: String) -> StyleBoxTexture:
	var margin := 16 if kind == "small" or kind == "icon" else 24
	var content := 6 if kind == "icon" else 10
	var s := style("buttons/%s_%s.png" % [kind, state], margin, content)
	# 拟物按钮的下半部分是厚底边；文字要放在上平面中心，而不是整块按钮的几何中心。
	match kind:
		"primary":
			s.content_margin_top = 4
			s.content_margin_bottom = 20
		"secondary":
			s.content_margin_top = 4
			s.content_margin_bottom = 16
		"small":
			s.content_margin_top = 2
			s.content_margin_bottom = 12
	return s

## 大卡片（维度卡那种 300×112 的）。**不能拿按钮图当底**：`buttons/*.png` 是
## 160×64 的拟物图，上半是平面、下半 24 行是透明 + 一条洋红高光线；9-slice
## 拉高到一百多像素时，中间那段透明会被拉伸，字就落在悬空的斜边上。
## 这里改用 `kit/panel_small.png`（128×128 的纯面板，内部均匀），拉到任意尺寸都平。
static func card_button(state: String, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var s := style("kit/panel_small.png", 32, 10)
	var c := tint.lerp(Color.WHITE, 0.72)
	match state:
		"hover":
			s.modulate_color = c.lightened(0.14)
		"pressed":
			s.modulate_color = c.darkened(0.12)
		"disabled":
			s.modulate_color = c.lerp(Color(0.38, 0.36, 0.42), 0.75)
		"focus":
			s.modulate_color = c.lightened(0.06)
		_:
			s.modulate_color = c
	return s


## 卡片按钮的通用外观（五态样式 + 字色）。文字仍由调用方放 Label。
static func apply_card_button(button: Button, tint: Color = Color.WHITE) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, card_button(state, tint))
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.82))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.88, 0.58))
	button.add_theme_color_override("font_disabled_color", Color(0.52, 0.46, 0.52))
	button.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.08))
	button.add_theme_constant_override("outline_size", 4)


static func apply_button(button: Button, kind: String = "secondary") -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, button(kind, state))
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.82))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.88, 0.58))
	button.add_theme_color_override("font_disabled_color", Color(0.52, 0.46, 0.52))
	button.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.08))
	button.add_theme_constant_override("outline_size", 4)
	# Button 自身文字受拟物底边影响，改用 Label 精确放在上平面。
	var text := button.text
	if text != "":
		button.text = ""
		var label := Label.new()
		label.name = "UILabel"
		label.text = text
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.set_anchors_preset(Control.PRESET_FULL_RECT)
		var top := 4.0
		var bottom := 16.0
		match kind:
			"primary":
				bottom = 20.0
			"small":
				top = 2.0
				bottom = 12.0
		label.offset_left = 8.0
		label.offset_right = -8.0
		label.offset_top = top
		label.offset_bottom = -bottom
		label.add_theme_font_size_override("font_size", button.get_theme_font_size("font_size"))
		label.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
		label.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.08))
		label.add_theme_constant_override("outline_size", 4)
		button.add_child(label)


static func set_button_text(button: Button, text: String) -> void:
	button.set_meta("ui_text", text)
	var label := button.get_node_or_null("UILabel") as Label
	if label != null:
		label.text = text
	else:
		button.text = text

static func slot() -> StyleBoxTexture:
	return style("hud/skill_slot.png", 8, 2)

static func minimap() -> StyleBoxTexture:
	return style("hud/minimap_frame_clear.png", 12, 2)

static func bar_tex(kind: String) -> Texture2D:
	return tex("bars/bar_%s.png" % kind)


# ── 背包 / 武器附魔独立样式 ────────────────────────────────────────────


static func _bag_box(bg: Color, border: Color, width: int = 2,
		radius: int = 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.corner_detail = 1
	s.content_margin_left = 2.0
	s.content_margin_right = 2.0
	s.content_margin_top = 2.0
	s.content_margin_bottom = 2.0
	return s


## 背包物品卡（书库 / 卷轴库 / 附魔卷轴列表）。
static func bag_card(state: String, marked: bool = false,
		accent: Color = Color.TRANSPARENT, current: bool = false) -> StyleBoxFlat:
	var bg := Color("0d1a34").lerp(accent, 0.06) if accent.a > 0.0 else Color("0d1a34")
	var border := BAG_LINE
	if marked:
		border = BAG_BRASS_LIGHT
	if current:
		border = BAG_CYAN
	var width := 2 if (marked or current) else 1
	match state:
		"hover":
			bg = Color("182c50").lerp(accent, 0.08) if accent.a > 0.0 else Color("182c50")
			border = BAG_GOLD_HI
			width = 2
		"pressed":
			bg = Color("081326")
			border = BAG_BRASS
			width = 2
		"focus":
			bg = Color("15294b").lerp(accent, 0.08) if accent.a > 0.0 else Color("15294b")
			border = BAG_CYAN_HI
			width = 2
		"disabled":
			bg = Color("0a1224")
			border = Color("243854")
			width = 1
	return _bag_box(bg, border, width)


## 出战槽 / 法杖小槽（比书库卡更深的底）。
static func bag_slot(state: String, marked: bool = false,
		current: bool = false) -> StyleBoxFlat:
	var bg := Color("0a162d")
	var border := BAG_LINE
	if marked:
		border = BAG_BRASS_LIGHT
	if current:
		border = BAG_CYAN
	var width := 2 if (marked or current) else 1
	match state:
		"hover":
			bg = Color("152b4c")
			border = BAG_GOLD_HI
			width = 2
		"pressed":
			bg = Color("071124")
			border = BAG_BRASS
			width = 2
		"focus":
			bg = Color("122645")
			border = BAG_CYAN_HI
			width = 2
		"disabled":
			bg = Color("081020")
			border = Color("1f3350")
			width = 1
	return _bag_box(bg, border, width)


## 法器（法杖）展示卡 / 详情图标框。
static func bag_staff(state: String, marked: bool = true) -> StyleBoxFlat:
	var bg := Color("0e2039")
	var border := BAG_BRASS_LIGHT if marked else BAG_LINE
	match state:
		"hover":
			bg = Color("173152")
			border = BAG_GOLD_HI
		"pressed":
			bg = Color("09162a")
			border = BAG_BRASS
		"focus":
			bg = Color("132b4b")
			border = BAG_CYAN_HI
		"disabled":
			bg = Color("0a1324")
			border = Color("243854")
	return _bag_box(bg, border, 2)


## 附魔面板里的展示框 / 说明框。
static func bag_inner_panel() -> StyleBoxFlat:
	var s := _bag_box(Color("09152b"), BAG_LINE, 1)
	s.content_margin_left = 8.0
	s.content_margin_right = 8.0
	s.content_margin_top = 6.0
	s.content_margin_bottom = 6.0
	return s


## 底部详情栏里的图标槽。
static func bag_detail_slot() -> StyleBoxFlat:
	return _bag_box(Color("071023"), BAG_LINE, 1)


## 返回 / 完成按钮。
static func bag_action_button(state: String, primary: bool = false) -> StyleBoxFlat:
	var bg := Color("11233f") if not primary else Color("17345a")
	var border := BAG_BRASS_LIGHT
	match state:
		"hover":
			bg = Color("1b385e") if not primary else Color("214676")
			border = BAG_GOLD_HI
		"pressed":
			bg = Color("0a172c")
			border = BAG_BRASS
		"focus":
			bg = Color("183253")
			border = BAG_CYAN_HI
		"disabled":
			bg = Color("0a1324")
			border = Color("243854")
	var s := _bag_box(bg, border, 2, 5)
	s.content_margin_left = 10.0
	s.content_margin_right = 10.0
	s.content_margin_top = 5.0
	s.content_margin_bottom = 5.0
	return s


## 右上角明显的关闭 / 返回按钮。
static func bag_close(state: String) -> StyleBoxFlat:
	var bg := Color("321b26")
	var border := BAG_BRASS_LIGHT
	match state:
		"hover":
			bg = Color("532a36")
			border = BAG_GOLD_HI
		"pressed":
			bg = Color("22111a")
			border = BAG_BRASS
		"focus":
			bg = Color("472431")
			border = BAG_CYAN_HI
		"disabled":
			bg = Color("161b28")
			border = Color("3a4356")
	var s := _bag_box(bg, border, 2, 5)
	return s


static func bag_notice_box() -> StyleBoxFlat:
	var s := _bag_box(Color(0.14, 0.075, 0.10, 0.96), Color("e0a94c"), 1, 4)
	s.content_margin_left = 8.0
	s.content_margin_right = 8.0
	s.content_margin_top = 2.0
	s.content_margin_bottom = 2.0
	return s


static func apply_bag_button(button: Button, primary: bool = false,
		font_size: int = 15) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, bag_action_button(state, primary))
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", BAG_GOLD_HI)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", BAG_GOLD)
	button.add_theme_color_override("font_disabled_color", Color("6a768c"))
	button.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.12))
	button.add_theme_constant_override("outline_size", 4)


static func apply_bag_close(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, bag_close(state))
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", BAG_GOLD_HI)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", BAG_GOLD)
	button.add_theme_color_override("font_outline_color", Color(0.10, 0.05, 0.06))
	button.add_theme_constant_override("outline_size", 4)
