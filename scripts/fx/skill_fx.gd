class_name SkillFx
extends RefCounted
## 技能施放特效：团队技能（恢复 X / 狂战士 C / 勇者爆发 V）+ 主角绝技（I）。
##
## 素材：assets/sprites/fx/skills/<id>_00..05.png（96×96）
## 分镜见 docs/art/fx/技能特效美术规范.md §3。
## 和 SkillRing 的分工：SkillRing 画"范围圈"（半径准确），这里画"人身上的演出"。

const DIR := "res://assets/sprites/fx/skills/"
const FRAMES := 6
const IDS := ["heal", "berserk", "burst", "purify", "decay", "oxygenate", "mud_feast"]


static func _frames(id: String) -> Array:
	var out: Array = []
	for i in FRAMES:
		var p := "%s%s_%02d.png" % [DIR, id, i]
		if ResourceLoader.exists(p):
			out.append(load(p))
	return out


## 在 pos 播一段技能演出。
static func spawn(parent: Node, pos: Vector3, id: String) -> Node3D:
	if parent == null or not parent.is_inside_tree() or not IDS.has(id):
		return null
	var frames := _frames(id)
	if frames.is_empty():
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
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.cast_shadow = 0
	s.pixel_size = 0.046
	s.add_to_group("skill_fx")
	parent.add_child(s)
	s.global_position = Vector3(pos.x, 0.12, pos.z)
	s.play("default")
	var tw := s.create_tween()
	tw.tween_property(s, "modulate:a", 0.0, 0.2).set_delay(0.35)
	tw.tween_callback(s.queue_free)
	return s
