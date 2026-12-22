extends Node
## 怪物逐帧契约回归：帧数、帧尺寸、12fps、脚底 offset。不测实现内部，只测场景对外可见的视觉契约。

const EXPECT := {
	"slime": {"size": Vector2i(64, 64), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4}},
	"goblin": {"size": Vector2i(64, 64), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4}},
	"acid_spitter": {"size": Vector2i(64, 64), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4}},
	"beast": {"size": Vector2i(96, 96), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4}},
	"boss_bear": {"size": Vector2i(128, 128), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4, "special_slam": 6, "special_roar": 6}},
	"boss_mystery": {"size": Vector2i(128, 160), "actions": {"idle": 4, "hover": 6, "special": 6, "spawn": 4}},
	# death 只留 2 帧：交付 v2 的 death_02..05 是站立姿势（导出错行），运行时裁掉
	"guardian": {"size": Vector2i(112, 112), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 2, "spawn": 4, "special_slam": 6, "special": 6}},
	# 四位护法（2026-12-07 交付）：各自的完整 8 个动作
	"guardian_tree": {"size": Vector2i(112, 112), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4, "special_slam": 6, "special": 6}},
	"guardian_archmage": {"size": Vector2i(112, 112), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4, "special_slam": 6, "special": 6}},
	"guardian_soul": {"size": Vector2i(112, 112), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4, "special_slam": 6, "special": 6}},
	"guardian_undying": {"size": Vector2i(112, 112), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4, "special_slam": 6, "special": 6}},
	# 沙漠机器人（2026-12-20）：四位精英 112×112 · 大 BOSS 144×144，各 8 个动作
	"robot_shield": {"size": Vector2i(112, 112), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4, "special_slam": 6, "special": 6}},
	"robot_cannon": {"size": Vector2i(112, 112), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4, "special_slam": 6, "special": 6}},
	"robot_blade": {"size": Vector2i(112, 112), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4, "special_slam": 6, "special": 6}},
	"robot_bomb": {"size": Vector2i(112, 112), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4, "special_slam": 6, "special": 6}},
	"boss_robot": {"size": Vector2i(144, 144), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4, "special_slam": 6, "special": 6}},
	# 海洋 BOSS 克苏鲁大章鱼（2026-12-21）：176×176，8 个动作
	"boss_octopus": {"size": Vector2i(176, 176), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4, "special_slam": 6, "special": 6}},
	# 圣殿 BOSS 六翼太阳审判者（2026-12-22）：128×128，8 个动作（砸锤 special_slam + 咆哮 special_roar）
	"boss_seraph": {"size": Vector2i(128, 128), "actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4, "special_slam": 6, "special_roar": 6}},
}

## 同 id、不同贴图变体（EnemyBase.sprite_variant）：同一个场景换上另一套帧。
## key = "场景 id/变体名"。
const VARIANTS := {
	"slime/ocean": {"scene": "slime", "variant": "ocean", "size": Vector2i(64, 64),
		"actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4}},
	"goblin/ocean": {"scene": "goblin", "variant": "ocean", "size": Vector2i(64, 64),
		"actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4}},
	"beast/ocean": {"scene": "beast", "variant": "ocean", "size": Vector2i(96, 96),
		"actions": {"idle": 4, "move": 6, "attack": 6, "hurt": 2, "death": 6, "spawn": 4}},
}


var _fails := 0

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	for id in EXPECT:
		var path := "res://scenes/enemies/%s.tscn" % id
		var node: Node3D = load(path).instantiate()
		add_child(node)
		await get_tree().process_frame
		var sprite := node.get_node_or_null("Sprite") as AnimatedSprite3D
		_check(sprite != null, "%s 有 AnimatedSprite3D" % id)
		if sprite != null:
			_check_frames(id, sprite)
		node.queue_free()
		await get_tree().process_frame
	for key in VARIANTS:
		var v: Dictionary = VARIANTS[key]
		var node: Node3D = load("res://scenes/enemies/%s.tscn" % v["scene"]).instantiate()
		node.set("sprite_variant", v["variant"])
		add_child(node)
		await get_tree().process_frame
		var sprite := node.get_node_or_null("Sprite") as AnimatedSprite3D
		_check(sprite != null, "%s 有 AnimatedSprite3D" % key)
		if sprite != null:
			_check_frames(key, sprite, v)
		node.queue_free()
		await get_tree().process_frame
	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()

func _check_frames(id: String, sprite: AnimatedSprite3D, data_in: Dictionary = {}) -> void:
	var data: Dictionary = EXPECT[id] if data_in.is_empty() else data_in
	var frames := sprite.sprite_frames
	_check(frames != null, "%s 有 SpriteFrames" % id)
	if frames == null:
		return
	for action in data["actions"]:
		var want: int = data["actions"][action]
		_check(frames.has_animation(action), "%s 有动作 %s" % [id, action])
		if not frames.has_animation(action):
			continue
		_check(frames.get_frame_count(action) == want, "%s %s 帧数=%d" % [id, action, want])
		_check(is_equal_approx(frames.get_animation_speed(action), 12.0), "%s %s 12fps" % [id, action])
		for i in range(frames.get_frame_count(action)):
			var tex := frames.get_frame_texture(action, i)
			_check(tex != null and tex.get_size() == Vector2(data["size"]), "%s %s_%02d 尺寸" % [id, action, i])
	var idle := frames.get_frame_texture("idle", 0)
	if idle != null:
		_check(is_equal_approx(sprite.offset.y, idle.get_height() / 2.0), "%s 脚底 offset=帧高/2" % id)

func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
