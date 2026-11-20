@tool
extends EditorScript
##
## Sylwen 精灵帧一键导入（Godot 4）
##
## 在 Godot 编辑器里打开本文件 -> 菜单「文件 / File -> 运行 / Run」执行。
## 脚本会在 FRAMES_DIR 下找到 21 张 PNG，按文件名顺序组装成
## SpriteFrames 资源，保存为 FRAMES_DIR/sylwen.tres，并输出 .import 路径。
##
## 注意：Godot 4.x / 4.5 使用 SpriteFrames.add_frame(anim, texture)。
##

const FRAMES_DIR := "res://assets/sprites/actors/sylwen/frames"
const OUT_PATH := "res://assets/sprites/actors/sylwen/frames/sylwen.tres"

# 动作 -> [帧数, 是否循环]
const ANIMS := {
	"idle": [4, true],
	"walk": [6, true],
	"attack": [5, false],
	"death": [6, false],
}

const FPS := 15


func _run() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")

	for action in ANIMS.keys():
		var count: int = ANIMS[action][0]
		var loop: bool = ANIMS[action][1]
		frames.add_animation(action)
		frames.set_animation_speed(action, FPS)
		frames.set_animation_loop(action, loop)

		for i in range(count):
			var path := "%s/%s_%02d.png" % [FRAMES_DIR, action, i]
			if not ResourceLoader.exists(path):
				push_error("缺少帧: " + path)
				return
			var tex: Texture2D = load(path)
			frames.add_frame(action, tex)

	var err := ResourceSaver.save(frames, OUT_PATH)
	if err != OK:
		push_error("保存失败: %d" % err)
		return

	print("Sylwen SpriteFrames 已生成: ", OUT_PATH)
	print("  动画: idle(4,循环) walk(6,循环) attack(5) death(6)  @ ", FPS, " FPS")
