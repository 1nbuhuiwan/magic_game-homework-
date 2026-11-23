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
	return style("buttons/%s_%s.png" % [kind, state], margin, content)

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

static func slot() -> StyleBoxTexture:
	return style("hud/skill_slot.png", 8, 2)

static func minimap() -> StyleBoxTexture:
	return style("hud/minimap_frame.png", 12, 2)

static func bar_tex(kind: String) -> Texture2D:
	return tex("bars/bar_%s.png" % kind)
