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

## 维度界面点「继续游戏」时先插个旗，等关卡场景装好了再去读。
## 直接读会读空 —— 那时候玩家和关卡都还没进树。
var _pending_load: bool = false
var _pending_slot: int = 1


func has_save() -> bool:
	return FileAccess.file_exists(_slot_path(1))


## 「继续游戏」：标记下一次进关卡时自动读档。
func request_load(slot: int = 1) -> void:
	_pending_load = true
	_pending_slot = slot


## 关卡 _ready 里问一次，取完就清掉，避免重开场景又读一遍。
func consume_pending_load() -> bool:
	var pending := _pending_load
	_pending_load = false
	return pending


func pending_slot() -> int:
	return _pending_slot


func save_game(slot: int = 1) -> Error:
	var payload := {
		"version": SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"state": GameState.to_dict(),
		"survival": Survival.to_dict(),
		"mage": Mage.to_dict(),
		"dimension": Dimensions.to_dict(),
		"hero": HeroStats.to_dict(),
		"spellbook": SpellBook.to_dict(),
		"level": _collect_level(),
		"player": _collect_player(),
	}
	# **原子写**：先写 .tmp，成功后再 rename 覆盖正式档。
	# 直接覆写的话，写到一半崩溃会把旧存档也毁掉（审查 M5）。
	var final_path := _slot_path(slot)
	var tmp_path := final_path + ".tmp"
	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		var err := FileAccess.get_open_error()
		push_error("存档写入失败：%s" % error_string(err))
		return err
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	var abs_final := ProjectSettings.globalize_path(final_path)
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var rename_err := DirAccess.rename_absolute(abs_tmp, abs_final)
	if rename_err != OK:
		push_error("存档改名失败：%s" % error_string(rename_err))
		DirAccess.remove_absolute(abs_tmp)
		return rename_err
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

	var parser := JSON.new()
	if parser.parse(raw) != OK or typeof(parser.data) != TYPE_DICTIONARY:
		load_failed.emit("存档内容不是合法 JSON。")
		return false
	var data: Dictionary = parser.data
	if int(data.get("version", 0)) != SAVE_VERSION:
		load_failed.emit("存档版本不匹配（需要 %d）。" % SAVE_VERSION)
		return false

	# 顺序有讲究：先换法师组合，再套数值，最后摆位置和关卡进度。
	Dimensions.from_dict(data.get("dimension", {}))
	HeroStats.from_dict(data.get("hero", {}))
	Mage.from_dict(data.get("mage", {}))
	GameState.from_dict(data.get("state", {}))
	Survival.from_dict(data.get("survival", {}))
	SpellBook.from_dict(data.get("spellbook", {}))
	_apply_player(data.get("player", {}))
	_apply_level(data.get("level", {}))
	game_loaded.emit()
	return true


func delete_save(slot: int = 1) -> void:
	var path := _slot_path(slot)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func save_path(slot: int = 1) -> String:
	return ProjectSettings.globalize_path(_slot_path(slot))


## 只看一眼存档点里记的等级，不真的读档。
## 结算界面要拿它和当前等级对比，好让玩家看见"会回滚到几级"。
## 没有存档就返回 -1。
func checkpoint_level(slot: int = 1) -> int:
	var path := _slot_path(slot)
	if not FileAccess.file_exists(path):
		return -1
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return -1
	var raw := file.get_as_text()
	file.close()
	var parser := JSON.new()
	if parser.parse(raw) != OK or typeof(parser.data) != TYPE_DICTIONARY:
		return -1
	var state: Variant = (parser.data as Dictionary).get("state", {})
	if typeof(state) != TYPE_DICTIONARY:
		return -1
	return int((state as Dictionary).get("level", -1))


func _slot_path(slot: int) -> String:
	return "user://save_slot_%02d.json" % slot


func _collect_player() -> Dictionary:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return {}
	return {
		"position": [player.global_position.x, player.global_position.y, player.global_position.z],
	}


func _collect_level() -> Dictionary:
	var level := get_tree().get_first_node_in_group("level")
	if level == null or not level.has_method("to_dict"):
		return {}
	return level.to_dict() as Dictionary


func _apply_level(data: Dictionary) -> void:
	var level := get_tree().get_first_node_in_group("level")
	if level == null or not level.has_method("from_dict"):
		return
	level.from_dict(data)


func _apply_player(data: Dictionary) -> void:
	if data.is_empty():
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var pos: Variant = data.get("position", null)
	if pos is Array and (pos as Array).size() == 3:
		player.global_position = Vector3(pos[0], pos[1], pos[2])
