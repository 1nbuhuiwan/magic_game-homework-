extends Node
## 对话系统。
##
## 台词数据放在 res://data/dialogue/*.json，一段对话一个 id。
## 播放方式：start("intro") → 玩家按 E/空格 → advance() → 播完 emit dialogue_finished。
## 分支、条件、播完触发任务这些先留空，等剧情铺开再加，接口已经在这儿了。

const DIALOGUE_DIR := "res://data/dialogue"

signal line_shown(speaker: String, text: String)

var _banks: Dictionary = {}
var _active_id: String = ""
var _lines: Array = []
var _index: int = 0


func _ready() -> void:
	_load_all()


func is_active() -> bool:
	return _active_id != ""


func start(dialogue_id: String) -> void:
	var entry: Dictionary = _bank(dialogue_id)
	var lines: Array = entry.get("lines", [])
	if lines.is_empty():
		push_warning("对话 '%s' 没有内容。" % dialogue_id)
		return
	_active_id = dialogue_id
	_lines = lines
	_index = 0
	EventBus.dialogue_started.emit()
	_show_current()


## 临时说一句话（不用建 json）。给"门还锁着""还差几位护法"这类系统提示用。
## 和 start() 一样走 line_shown → 玩家按 E/空格 → advance() → dialogue_finished。
func say(speaker: String, text: String) -> void:
	_active_id = "ad_hoc"
	_lines = [{"speaker": speaker, "text": text}]
	_index = 0
	EventBus.dialogue_started.emit()
	_show_current()


func advance() -> void:
	if not is_active():
		return
	_index += 1
	if _index >= _lines.size():
		_finish()
		return
	_show_current()


func abort() -> void:
	if is_active():
		_finish()


func reload() -> void:
	_banks.clear()
	_load_all()


func _finish() -> void:
	var finished_id := _active_id
	_active_id = ""
	_lines = []
	_index = 0
	EventBus.dialogue_finished.emit()
	GameState.set_flag("talked_%s" % finished_id)


func _show_current() -> void:
	var line: Dictionary = _lines[_index]
	line_shown.emit(str(line.get("speaker", "")), str(line.get("text", "")))


func _bank(dialogue_id: String) -> Dictionary:
	if _banks.has(dialogue_id):
		return _banks[dialogue_id]
	push_warning("找不到对话 '%s'。" % dialogue_id)
	return {}


func _load_all() -> void:
	var dir := DirAccess.open(DIALOGUE_DIR)
	if dir == null:
		push_warning("对话目录不存在：%s" % DIALOGUE_DIR)
		return
	for file_name in dir.get_files():
		if not file_name.ends_with(".json"):
			continue
		var path := "%s/%s" % [DIALOGUE_DIR, file_name]
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		file.close()
		if typeof(parsed) != TYPE_DICTIONARY:
			push_warning("对话文件格式不对：%s" % path)
			continue
		for key in (parsed as Dictionary):
			_banks[key] = (parsed as Dictionary)[key]
