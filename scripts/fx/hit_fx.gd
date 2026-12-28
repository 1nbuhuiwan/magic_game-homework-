class_name HitFx
extends RefCounted
## 属性命中粒子：打中敌人的那一刻，在命中点放一段 6 帧的元素特效。
##
## 素材：assets/sprites/fx/hits/<element>_00..05.png（64×64，billboard）
## 分镜与配色见 docs/art/fx/技能特效美术规范.md §2。
## 约定：**特效必须跟着属性走**——火弹打出来是火星、冰弹是冰棱、暗弹是紫雾，不能都用同一种。

const DIR := "res://assets/sprites/fx/hits/"
const FRAMES := 6


## 元素编号 → 特效名。水和冰共用一套冷色但图形不同，暗用紫雾。
static func fx_name(kind: int) -> String:
	match kind:
		Elements.Kind.FIRE:
			return "fire"
		Elements.Kind.ICE:
			return "ice"
		Elements.Kind.WIND:
			return "wind"
		Elements.Kind.WATER:
			return "water"
		Elements.Kind.DARK:
			return "dark"
		_:
			return "arcane"


static func _frames(name: String) -> Array:
	var out: Array = []
	for i in FRAMES:
		var p := "%s%s_%02d.png" % [DIR, name, i]
		if ResourceLoader.exists(p):
			out.append(load(p))
	return out


## 在 pos 放一次命中特效。scale 让不同体型的敌人有大小差别。
static func spawn(parent: Node, pos: Vector3, element: int, scale: float = 1.0) -> Node3D:
	if parent == null or not parent.is_inside_tree():
		return null
	var frames := _frames(fx_name(element))
	if frames.is_empty():
		return null
	var s := AnimatedSprite3D.new()
	var af := SpriteFrames.new()
	if not af.has_animation("default"):
		af.add_animation("default")
	for f in frames:
		af.add_frame("default", f)
	af.set_animation_speed("default", 16.0)
	af.set_animation_loop("default", false)
	s.sprite_frames = af
	s.animation = "default"
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.cast_shadow = 0
	s.pixel_size = 0.032 * maxf(0.6, scale)
	s.add_to_group("hit_fx")
	parent.add_child(s)
	s.global_position = Vector3(pos.x, maxf(pos.y, 0.35), pos.z)
	s.play("default")
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, 0.12).set_delay(0.3)
	tw.tween_callback(s.queue_free)
	return s
