extends CanvasLayer
## 对话框。
##
## 平时隐藏，DialogueSystem 一开播就显示。
## 对话中的 E / 空格用来翻页 —— 它的 _unhandled_input 比玩家先跑，
## 并且会把输入标记为已处理，所以不会顺手又把 NPC 对话触发一遍。

@onready var root: Control = $Root
@onready var speaker_label: Label = $Root/Panel/Margin/Lines/Speaker
@onready var body_label: Label = $Root/Panel/Margin/Lines/Body

## 选项模式：非空时，E/空格不再翻页，改成数字键 1/2/3 或鼠标点选。
var _choices: VBoxContainer = null
var _choice_cb: Callable


func _ready() -> void:
	$Root/Panel.add_theme_stylebox_override("panel", UITheme.panel("dialogue"))
	root.visible = false
	add_to_group("dialogue_box")
	DialogueSystem.line_shown.connect(_on_line_shown)
	EventBus.dialogue_started.connect(_on_started)
	EventBus.dialogue_finished.connect(_on_finished)


func _unhandled_input(event: InputEvent) -> void:
	if not root.visible:
		return
	if _choices != null:
		# 选项模式：数字键直接选；翻页键不要吞掉选择
		if event is InputEventKey and event.pressed and not event.echo:
			var idx := -1
			match (event as InputEventKey).keycode:
				KEY_1: idx = 0
				KEY_2: idx = 1
				KEY_3: idx = 2
			if idx >= 0:
				_pick(idx)
				get_viewport().set_input_as_handled()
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
	if _choices != null:
		return
	root.visible = false


func _on_line_shown(speaker: String, text: String) -> void:
	speaker_label.text = speaker
	speaker_label.visible = speaker != ""
	body_label.text = text


## 显示一个带选项的对话（圣殿门的两个去向）。
## on_pick 收到被选中的下标，调用前会把对话框关掉。
func show_choices(speaker: String, prompt: String, options: Array, on_pick: Callable) -> void:
	root.visible = true
	speaker_label.text = speaker
	speaker_label.visible = speaker != ""
	body_label.text = prompt
	_clear_choices()
	_choice_cb = on_pick
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 6)
	for i in options.size():
		var b := Button.new()
		b.text = "%d. %s" % [i + 1, str(options[i])]
		b.custom_minimum_size = Vector2(0, 40)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 18)
		UITheme.apply_button(b, "secondary")
		b.pressed.connect(_pick.bind(i))
		_choices.add_child(b)
	$Root/Panel/Margin/Lines.add_child(_choices)


var _picking: bool = false


func _pick(index: int) -> void:
	# 连点两下 / 数字键 + 鼠标同时触发时只认第一次（否则场景会被切两次）
	if _picking or not _choice_cb.is_valid():
		return
	_picking = true
	var cb := _choice_cb
	_close_choices()
	_picking = false
	cb.call(index)


func _close_choices() -> void:
	_choice_cb = Callable()
	_clear_choices()
	root.visible = false


func _clear_choices() -> void:
	if _choices != null and is_instance_valid(_choices):
		_choices.queue_free()
	_choices = null
