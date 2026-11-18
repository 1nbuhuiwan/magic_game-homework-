extends SceneTree
## 全身帧运行时自检：确认 12 个角色都能加载、能播、帧数对。
## 用法：godot --headless --path . --script tools/_frametest.gd

const IDS := ["fire", "ice", "wind", "arcane", "skeleton", "shark", "mud",
	"slime", "goblin", "beast", "acid", "bear"]
const EXPECT := {"idle": 4, "walk": 6, "attack": 5, "death": 6}

var _done := false


func _process(_delta: float) -> bool:
	if _done:
		return false
	_done = true
	var fails := 0
	for id in IDS:
		var actor := FrameActor.new()
		root.add_child(actor)
		actor.set_palette(id)
		var sf: SpriteFrames = actor._sprite.sprite_frames
		var line := "%-9s" % id
		for action in ["idle", "walk", "attack", "death"]:
			var n := sf.get_frame_count(action)
			var want: int = EXPECT.get(action, 6)
			if id == "bear":
				want = {"idle": 4, "walk": 6, "attack": 6, "death": 8}[action]
			var ok := n == want
			if not ok:
				fails += 1
			line += "  %s=%d%s" % [action, n, "" if ok else "(应%d!)" % want]
		var spd := sf.get_animation_speed("idle")
		if spd != 15:
			line += "  帧率=%d(应15!)" % spd
			fails += 1
		if sf.get_animation_loop("idle") != true \
				or sf.get_animation_loop("attack") != false:
			line += "  循环标记错!"
			fails += 1
		actor.play_attack()
		actor.play_death()
		actor.set_motion(1.0, true)
		actor.set_tint(Color.WHITE)
		if not actor.facing_left():
			line += "  朝向错!"
			fails += 1
		print(line)
		actor.queue_free()
	print()
	if fails == 0:
		print("✅ 全部角色运行时自检通过")
	else:
		print("❌ %d 项失败" % fails)
	quit(0 if fails == 0 else 1)
	return true
