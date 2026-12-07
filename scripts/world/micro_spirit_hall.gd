extends Area3D
## 魔法殿堂：森林沿途四处，各给一种自然力量（树 / 河 / 动物 / 秘法）。
##
## 原文（飞书《森林.docx》）：四处魔法殿堂分别为主角提取树、河流、动物、秘法的自然力量；
## 集齐四种才能进圣殿。这里是"建筑 + 交互 + 获得力量的演出"，效果由 ForestPowers 记着。
##
## 美术（2026-12-07 定稿）：**2D 整张像素立绘**（256×256，billboard），
## 结构/配色/演出分镜见 docs/art/halls/魔法殿堂美术标准.md。
## 交互：走近 3m 内按 F → 播 6 帧获得力量演出 → 门口与玩家身上各一次 → 文字变"已获得"。

const POWERS := {
	"tree": {"name": "树之殿堂", "power": "树木的青睐", "color": Color(0.45, 0.62, 0.30)},
	"river": {"name": "河之殿堂", "power": "河流的力量", "color": Color(0.30, 0.62, 0.82)},
	"beast": {"name": "动物之殿堂", "power": "动物的伙伴", "color": Color(0.85, 0.70, 0.38)},
	"arcane": {"name": "秘法之殿堂", "power": "秘法的原卷", "color": Color(0.55, 0.42, 0.78)},
}
const TEX_DIR := "res://assets/sprites/environment/forest/halls/"

@export var power_id: String = "tree"

var _taken := false
var _label: Label3D
var _sprite: Sprite3D
var _glow: OmniLight3D
var _glow_time: float = 0.0


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	add_to_group("interactable")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(9.0, 6.0, 7.0)
	shape.shape = box
	shape.position.y = 3.0
	add_child(shape)

	var data: Dictionary = POWERS.get(power_id, POWERS["tree"])
	var color: Color = data["color"]

	# 立绘：256×256，脚底锚点在底边，约 6.7m 高
	_sprite = Sprite3D.new()
	var path := TEX_DIR + "hall_%s_2d.png" % power_id
	if ResourceLoader.exists(path):
		_sprite.texture = load(path)
	_sprite.pixel_size = 0.026
	_sprite.offset = Vector2(0, 128)
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.cast_shadow = 0
	add_child(_sprite)

	# 门口的光：呼吸（1.1~1.7），让"里面有东西"能被看见
	_glow = OmniLight3D.new()
	_glow.light_color = color
	_glow.light_energy = 1.4
	_glow.omni_range = 11.0
	_glow.position = Vector3(0, 2.4, -2.6)
	add_child(_glow)

	_label = Label3D.new()
	_label.text = "%s · [F]" % str(data["name"])
	_label.font_size = 44
	_label.outline_size = 9
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position.y = 8.0
	add_child(_label)


func _process(delta: float) -> void:
	if _glow == null:
		return
	_glow_time += delta
	_glow.light_energy = 1.4 + sin(_glow_time * 2.2) * 0.3


func get_prompt() -> String:
	if _taken:
		return "%s（已获得）" % str(POWERS.get(power_id, {})["name"])
	return "进入 %s" % str(POWERS.get(power_id, {})["name"])


func interact() -> void:
	if _taken:
		return
	_taken = true
	var data: Dictionary = POWERS.get(power_id, POWERS["tree"])
	ForestPowers.grant(power_id)
	# 演出：门口光柱 + 主题符号 → 玩家身上再收束一次（分镜见美术标准 §4）
	BlessingFx.hall_power(get_parent(), global_position + Vector3(0, 0, -3.2), power_id)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and player.get_parent() != null:
		BlessingFx.hall_power(player.get_parent(), player.global_position, power_id)
	EventBus.micro_spirit_acquired.emit(str(data["power"]))
	_refresh()


func _refresh() -> void:
	if _sprite != null:
		_sprite.modulate = Color(1.12, 1.10, 1.04)
	if _glow != null:
		_glow.light_energy = 2.0
	if _label != null:
		_label.text = "%s（已获得）" % str(POWERS.get(power_id, {})["name"])
