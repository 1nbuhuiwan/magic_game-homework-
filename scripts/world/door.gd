class_name Door
extends Area3D
## 一扇能走的门：按 F 换场景。
##
## 和 Interactable 是同一套接口（prompt / get_prompt / interact），
## 所以玩家那一侧什么都不用改 —— 谁有 interact() 就跟谁交互。

@export var prompt: String = "进屋"
## 目标场景路径。留空的话只打日志，方便先摆门后接目的地。
@export_file("*.tscn") var target_scene: String = ""
## 转场前先黑屏的时长。门这种小转场不用太长。
@export var fade_time: float = 0.35

var _busy: bool = false


func interact() -> void:
	if _busy:
		return
	if target_scene.is_empty():
		push_warning("门 '%s' 没配目标场景。" % name)
		return
	_busy = true
	SceneRouter.go_to(target_scene, fade_time)


func get_prompt() -> String:
	return prompt
