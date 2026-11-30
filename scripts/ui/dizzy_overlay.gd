class_name DizzyOverlay
extends CanvasLayer
## 缺氧眩晕：把画面来回扭曲 + 泡水的青蓝色偏色。
##
## 不需要任何美术资源 —— 盖一张全屏 ColorRect，用 screen_texture shader 在代码里
## 建 shader（两条正弦波错开，做出"水在晃"的来回扭动）。
##
## 由 HUD 每帧喂 `amount`（0~1，来自 HeroStats.dizzy_amount()）。
## layer 故意设在 HUD 之下：只扭 3D 世界，不扭血条和技能格。

const SHADER_CODE := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;
uniform float speed = 2.6;

void fragment() {
	vec2 uv = SCREEN_UV;
	float wave = sin(uv.y * 16.0 + TIME * speed) * 0.6
			+ sin(uv.y * 6.0 - TIME * speed * 0.7) * 0.4;
	float sway = sin(TIME * 1.3) * 0.5 + 0.5;
	uv.x += wave * amount * 0.018 * sway;
	uv.y += wave * amount * 0.005;
	vec4 col = texture(screen_tex, uv);
	// 缺氧时整体偏青蓝，像视线泡在水里
	col.rgb = mix(col.rgb, vec3(0.62, 0.86, 1.0), amount * 0.16);
	COLOR = col;
}
"""

var amount: float = 0.0

var _rect: ColorRect
var _mat: ShaderMaterial


func _ready() -> void:
	layer = 0          # 3D 之上、HUD（layer 1）之下
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = SHADER_CODE
	_mat.shader = shader
	_rect.material = _mat
	add_child(_rect)


func _process(_delta: float) -> void:
	var a := clampf(amount, 0.0, 1.0)
	_rect.visible = a > 0.001
	if _rect.visible:
		_mat.set_shader_parameter("amount", a)
