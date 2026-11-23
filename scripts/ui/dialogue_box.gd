extends CanvasLayer
## 对话框。
##
## 平时隐藏，DialogueSystem 一开播就显示。
## 对话中的 E / 空格用来翻页 —— 它的 _unhandled_input 比玩家先跑，
## 并且会把输入标记为已处理，所以不会顺手又把 NPC 对话触发一遍。

@onready var root: Control = $Root
@onready var speaker_label: Label = $Root/Panel/Margin/Lines/Speaker
@onready var body_label: Label = $Root/Panel/Margin/Lines/Body


func _ready() -> void:
	$Root/Panel.add_theme_stylebox_override("panel", UITheme.panel("dialogue"))
	root.visible = false
	DialogueSystem.line_shown.connect(_on_line_shown)
	EventBus.dialogue_started.connect(_on_started)
	EventBus.dialogue_finished.connect(_on_finished)


func _unhandled_input(event: InputEvent) -> void:
	if not root.visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		DialogueSystem.advance()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cancel"):
		DialogueSystem.abort()
		get_viewport().set_input_as_handled()


func _on_started() -> void:
	root.visible = true


func _on_finished() -> void:
	root.visible = false


func _on_line_shown(speaker: String, text: String) -> void:
	speaker_label.text = speaker
	speaker_label.visible = speaker != ""
	body_label.text = text
