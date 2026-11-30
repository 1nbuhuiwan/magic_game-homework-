class_name UITheme
extends RefCounted
## 统一加载 assets/ui/ 下的 UI Kit，返回 9-slice 样式。

const ROOT := "res://assets/ui"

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
