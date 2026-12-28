extends RefCounted
## 测试里唯一的截图入口。
##
## 为什么要有这一层：CI / 无头模式（`--headless`）没有渲染上下文，
## `get_viewport().get_texture().get_image()` 会返回 null，直接 `.save_png()` 会抛
## `Cannot call method 'save_png' on a null value`，而且**会把当前函数整个中断** ——
## 后面那些断言就全被跳过了，测试却仍然"看起来跑完了"。
##
## 所以：截图只是"有渲染时顺手留证"，不是断言的一部分。拿不到图就安静返回 false。

static func shot(from: Node, path: String) -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	if from == null or not is_instance_valid(from):
		return false
	var vp := from.get_viewport()
	if vp == null:
		return false
	var tex := vp.get_texture()
	if tex == null:
		return false
	var img: Image = tex.get_image()
	if img == null:
		return false
	img.save_png(path)
	return true
