extends Node3D
## 关卡根节点。
##
## 目前只干两件事：摆正太阳、接快速存读档。
## 之后这里会长成"关卡装配处"：加载地图、生成怪物波次、切场景。

@export var sun_rotation_degrees: Vector3 = Vector3(-52.0, -38.0, 0.0)

@onready var sun: DirectionalLight3D = $Sun


func _ready() -> void:
	sun.rotation_degrees = sun_rotation_degrees
	# 回到战斗关卡：三条数值重新开始漂。
	# （镇上和屋里把 Survival.active 关了，这里要开回来。）
	Survival.active = true
	# 只清单局状态。**等级和经验留着** —— 那是角色成长，跨关累积。
	GameState.reset_run()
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
	elif key == KEY_R:
		# 右下角转盘转一格：换一本出战的魔法书
		SpellBook.rotate_active(1)
		get_viewport().set_input_as_handled()
	elif key == KEY_TAB:
		# 在主法师和祝福之间切出手权：主属性 ↔ 副属性（0.8 倍）。
		Mage.toggle_active()
		get_viewport().set_input_as_handled()
	# ESC 交给 PauseMenu —— 以前这里直接换场景，换完再调 get_viewport()
	# 就已经是 null 了，会把游戏干掉。
