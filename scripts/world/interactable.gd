class_name Interactable
extends Area3D
## 可交互物：NPC、宝箱、石碑、传送点都用它。
##
## 填个 dialogue_id 就能对话；要做别的行为，连 EventBus 或继承后重写 interact()。

@export var prompt: String = "对话"
@export var dialogue_id: String = "intro"
@export var one_shot: bool = false

var _used: bool = false


func interact() -> void:
	if one_shot and _used:
		return
	_used = true
	if dialogue_id != "":
		DialogueSystem.start(dialogue_id)


func get_prompt() -> String:
	return prompt
