extends Area3D
## 元素微精灵祭坛：F 获得对应元素的加护（森林沿途四处）。
##
## 和「魔法殿堂」是两套东西：
##   · 魔法殿堂（micro_spirit_hall.gd）→ 给 **自然力量**（ForestPowers：树/河/动物/秘法）
##   · 元素微精灵祭坛（本文件）      → 给 **元素加护**（Mage.acquire：火/冰/风/秘法）
## 2026-12-07 用户反馈"获得微精灵加护的交互物不见了"——它被并进殿堂时丢了，这里补回来。

@export var element_index: int = 0

var _taken := false
var _label: Label3D
var _sprite: Sprite3D


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	add_to_group("interactable")
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 2.0
	shape.shape = sphere
	add_child(shape)

	var data := _data()
	var elem_name := Elements.palette_name(data.spell.element if data != null and data.spell != null
			else Elements.Kind.NONE)
	var tex_path := "res://assets/sprites/environment/forest/shrines/shrine_%s.png" % elem_name
	# 立绘：底座 + 浮空晶体（96×128，脚底锚点在底边）
	var sprite := Sprite3D.new()
	if ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path)
	sprite.pixel_size = 0.021
	sprite.offset = Vector2(0, 64)
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.cast_shadow = 0
	add_child(sprite)
	_sprite = sprite

	_label = Label3D.new()
	_label.font_size = 48
	_label.outline_size = 10
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position.y = 3.6
	add_child(_label)
	_taken = Mage.is_acquired(element_index)
	_refresh()


func _element_name() -> String:
	var d := _data()
	return Elements.palette_name(d.spell.element if d != null and d.spell != null
			else Elements.Kind.NONE)


func _data() -> MageData:
	if element_index < 0 or element_index >= Mage.all.size():
		return null
	return Mage.all[element_index]


func _refresh() -> void:
	var data := _data()
	if data == null:
		return
	if _taken:
		_label.text = "%s · 已获得" % data.display_name
		_label.modulate = Color(0.75, 0.85, 0.75)
		if _sprite != null:
			_sprite.modulate = Color(0.62, 0.64, 0.60)
	else:
		_label.text = "%s · [F] 获得加护" % data.display_name
		_label.modulate = Color.WHITE
		if _sprite != null:
			_sprite.modulate = Color.WHITE


func get_prompt() -> String:
	var data := _data()
	if data == null:
		return "元素祭坛"
	if _taken:
		return "%s（已获得）" % data.display_name
	return "获得 %s 的加护" % data.display_name


func interact() -> void:
	if _taken:
		return
	var data := _data()
	if data == null:
		return
	_taken = true
	# 演出：祭坛脚下光环爆开 → 玩家身上再爆一次（分镜见美术标准）
	BlessingFx.shrine_bless(get_parent(), global_position, _element_name())
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and player.get_parent() != null:
		BlessingFx.shrine_bless(player.get_parent(), player.global_position, _element_name())
	# 只有真拿到才广播（以前 acquire 失败也报"获得加护"，见 M16）
	if Mage.acquire(element_index):
		EventBus.micro_spirit_acquired.emit(data.display_name)
	_refresh()
