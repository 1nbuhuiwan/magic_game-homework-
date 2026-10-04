extends Node
## 存档系统。
##
## 先做单槽位 JSON，够用而且方便肉眼看和手改（路径见下面的 SAVE_PATH）。
## 以后要扩成多槽位/云存档，改 _slot_path() 一个函数就行。
## 想作弊：直接改 user:// 下的 json 文件即可。

const SAVE_VERSION := 1

signal game_saved()
signal game_loaded()
signal load_failed(reason: String)


func has_save() -> bool:
	return FileAccess.file_exists(_slot_path(1))


func save_game(slot: int = 1) -> Error:
	var payload := {
		"version": SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"state": GameState.to_dict(),
		"survival": Survival.to_dict(),
		"player": _collect_player(),
	}
	var file := FileAccess.open(_slot_path(slot), FileAccess.WRITE)
	if file == null:
		var err := FileAccess.get_open_error()
		push_error("存档写入失败：%s" % error_string(err))
		return err
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	game_saved.emit()
	return OK


func load_game(slot: int = 1) -> bool:
	var path := _slot_path(slot)
	if not FileAccess.file_exists(path):
		load_failed.emit("没有找到存档：%s" % path)
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		load_failed.emit("存档打不开：%s" % error_string(FileAccess.get_open_error()))
		return false
	var raw := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		load_failed.emit("存档内容不是合法 JSON。")
		return false
	var data: Dictionary = parsed
	if int(data.get("version", 0)) != SAVE_VERSION:
		load_failed.emit("存档版本不匹配（需要 %d）。" % SAVE_VERSION)
		return false

	GameState.from_dict(data.get("state", {}))
	Survival.from_dict(data.get("survival", {}))
	_apply_player(data.get("player", {}))
	game_loaded.emit()
	return true


func delete_save(slot: int = 1) -> void:
	var path := _slot_path(slot)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func save_path(slot: int = 1) -> String:
	return ProjectSettings.globalize_path(_slot_path(slot))


func _slot_path(slot: int) -> String:
	return "user://save_slot_%02d.json" % slot


func _collect_player() -> Dictionary:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return {}
	return {
		"position": [player.global_position.x, player.global_position.y, player.global_position.z],
	}


func _apply_player(data: Dictionary) -> void:
	if data.is_empty():
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var pos: Variant = data.get("position", null)
	if pos is Array and (pos as Array).size() == 3:
		player.global_position = Vector3(pos[0], pos[1], pos[2])
