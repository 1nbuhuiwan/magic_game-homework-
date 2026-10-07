extends Node3D
## 关卡根节点。
##
## 目前只干两件事：摆正太阳、接快速存读档。
## 之后这里会长成"关卡装配处"：加载地图、生成怪物波次、切场景。

@export var sun_rotation_degrees: Vector3 = Vector3(-52.0, -38.0, 0.0)

@onready var sun: DirectionalLight3D = $Sun


func _ready() -> void:
	sun.rotation_degrees = sun_rotation_degrees
	GameState.reset()
	Survival.reset()
	Statuses.reset()
	Skills.reset()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := (event as InputEventKey).physical_keycode
	if key == KEY_F5:
		SaveSystem.save_game()
		get_viewport().set_input_as_handled()
	elif key == KEY_F9:
		SaveSystem.load_game()
		get_viewport().set_input_as_handled()
	elif key == KEY_TAB:
		# 在主法师和祝福之间切出手权：主属性 ↔ 副属性（0.8 倍）。
		Mage.toggle_active()
		get_viewport().set_input_as_handled()
	elif key == KEY_ESCAPE and not DialogueSystem.is_active():
		# 回主菜单，方便反复试不同的出战组合。
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
		get_viewport().set_input_as_handled()
