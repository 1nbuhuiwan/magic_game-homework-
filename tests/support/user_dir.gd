extends Node
## 打印引擎实际的 user:// 路径（runner 用它做测试隔离，不猜平台差异）。

func _ready() -> void:
	print("USER_DIR=" + ProjectSettings.globalize_path("user://"))
	get_tree().quit()
