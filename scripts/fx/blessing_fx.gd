class_name BlessingFx
extends RefCounted
## 殿堂 / 祭坛「获得力量」时的演出。
##
## 两套素材：
##   · 祭坛（元素加护）：fx/shrine/bless_00..05.png（160×160）
##   · 殿堂（自然力量）：fx/hall/power_<theme>_00..05.png（192×192）
## 玩法上都是"原地放一段 6 帧演出 + 玩家身上再放一次小爆发"，然后才发奖励。
## 分镜见 docs/art/halls/魔法殿堂美术标准.md 与 docs/art/shrines/元素微精灵祭坛美术标准.md。

const SHRINE_DIR := "res://assets/sprites/fx/shrine/"
const HALL_DIR := "res://assets/sprites/fx/hall/"


static func _frames(prefix: String, count: int) -> Array:
	var out: Array = []
	for i in count:
		var p := "%s_%02d.png" % [prefix, i]
		if ResourceLoader.exists(p):
			out.append(load(p))
	return out


## 在 pos 播一段地面演出（平铺）并返回节点；播完自毁。
static func play(parent: Node, pos: Vector3, frames: Array, pixel: float = 0.03) -> Node3D:
	if parent == null or frames.is_empty():
		return null
	var s := AnimatedSprite3D.new()
	var af := SpriteFrames.new()
	if not af.has_animation("default"):
		af.add_animation("default")
	for f in frames:
		af.add_frame("default", f)
	af.set_animation_speed("default", 12.0)
	af.set_animation_loop("default", false)
	s.sprite_frames = af
	s.animation = "default"
	# 面向镜头：这套图是"地面环 + 上升光柱"，平铺会把光柱压成一条地板亮带
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.cast_shadow = 0
	s.pixel_size = pixel
	s.add_to_group("blessing_fx")
	parent.add_child(s)
	s.global_position = Vector3(pos.x, 0.1, pos.z)
	s.play("default")
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, 0.35).set_delay(0.55)
	tw.tween_callback(s.queue_free)
	return s


## 元素祭坛的演出（bless_<element>_00..05，四元素各一套）。
static func shrine_bless(parent: Node, pos: Vector3, element: String = "arcane") -> void:
	play(parent, pos, _frames(SHRINE_DIR + "bless_" + element, 6), 0.032)


## 魔法殿堂的演出（power_<theme>_00..05）。
static func hall_power(parent: Node, pos: Vector3, theme: String) -> void:
	play(parent, pos, _frames(HALL_DIR + "power_" + theme, 6), 0.038)
