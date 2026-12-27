extends Node
## 圣殿元进度：记录已通关维度、给维度能力、算圣殿难度。
##
## 设计：每个维度终点都能进圣殿；通关越多，获得的维度能力越多、
## 圣殿 BOSS 的强度越低（反之越难）。进度单独存 user://temple_progress.json，
## 不跟单局存档绑死，切换维度不会丢。

signal changed()

const TEMPLE_IDS := ["forest", "desert", "ocean", "swamp", "volcano", "glacier"]
const ABILITIES := {
	"forest": {"name": "森林的祝福", "max_health": 20.0},
	"desert": {"name": "沙骨护甲", "damage": 0.12},
	"ocean": {"name": "潮汐", "attack_speed": 0.10},
	"swamp": {"name": "泥沼", "damage_taken": -0.12},
	"volcano": {"name": "熔火", "damage": 0.15},
	"glacier": {"name": "霜心", "attack_speed": 0.10},
}
const SAVE_PATH := "user://temple_progress.json"
const BASE_MAX_HEALTH := 100.0
## 2026-12-24：圣殿内每个已通关的不同普通维度额外 +10% 主角伤害，最多 +60%；
## 与维度能力自带的伤害加成（沙漠 +12% / 火山 +15%）相加，只作用于圣殿内。
const CLEAR_DAMAGE_STEP := 0.10
const CLEAR_DAMAGE_MAX := 0.60

var cleared: Dictionary = {}
var temple_cleared: bool = false
var in_temple: bool = false
var source_dimension: String = ""


func _ready() -> void:
	_load()


func is_cleared(id: String) -> bool:
	return bool(cleared.get(id, false))


func mark_cleared(id: String) -> void:
	if id == "" or id == "temple" or not ABILITIES.has(id):
		return
	if is_cleared(id):
		return
	cleared[id] = true
	_save()
	changed.emit()


func mark_temple_cleared() -> void:
	if temple_cleared:
		return
	temple_cleared = true
	_save()
	changed.emit()


func cleared_count() -> int:
	var n := 0
	for id in TEMPLE_IDS:
		if is_cleared(id):
			n += 1
	return n


## 圣殿解锁：**通关任意一个维度**就能从维度界面直接进圣殿（2026-12-23 用户要求）。
func temple_unlocked() -> bool:
	return cleared_count() >= 1


func cleared_ids() -> Array:
	var out: Array = []
	for id in TEMPLE_IDS:
		if is_cleared(id):
			out.append(id)
	return out


func ability_summary() -> String:
	var names: Array[String] = []
	for id in TEMPLE_IDS:
		if is_cleared(id):
			names.append("%s（%s）" % [ABILITIES[id]["name"], _dimension_name(id)])
	return "、".join(names) if not names.is_empty() else "尚无维度能力"


func max_health_bonus() -> float:
	var total := 0.0
	for id in TEMPLE_IDS:
		if is_cleared(id):
			total += float(ABILITIES[id].get("max_health", 0.0))
	return total


## 每个已通关的不同普通维度 +10%，最多 60%（重复通关不叠加）。
func clear_damage_bonus() -> float:
	return minf(CLEAR_DAMAGE_MAX, CLEAR_DAMAGE_STEP * float(cleared_ids().size()))


## 圣殿内主角伤害加成 = 维度能力自带的伤害（沙漠 +12% / 火山 +15%）+ 通关维度加成。
func damage_bonus() -> float:
	var total := clear_damage_bonus()
	for id in TEMPLE_IDS:
		if is_cleared(id):
			total += float(ABILITIES[id].get("damage", 0.0))
	return total


## 维度能力的一句话效果（选项面板展示用）。
func ability_text(id: String) -> String:
	var spec: Dictionary = ABILITIES.get(id, {})
	if spec.is_empty():
		return ""
	if spec.has("max_health"):
		return "生命上限 +%d" % roundi(float(spec["max_health"]))
	if spec.has("damage"):
		return "伤害 +%d%%" % roundi(float(spec["damage"]) * 100.0)
	if spec.has("attack_speed"):
		return "攻速 +%d%%" % roundi(float(spec["attack_speed"]) * 100.0)
	if spec.has("damage_taken"):
		return "受伤 -%d%%" % roundi(absf(float(spec["damage_taken"])) * 100.0)
	return ""


func attack_speed_bonus() -> float:
	var total := 0.0
	for id in TEMPLE_IDS:
		if is_cleared(id):
			total += float(ABILITIES[id].get("attack_speed", 0.0))
	return total


func damage_taken_scale() -> float:
	var total := 0.0
	for id in TEMPLE_IDS:
		if is_cleared(id):
			total += float(ABILITIES[id].get("damage_taken", 0.0))
	return clampf(1.0 + total, 0.5, 1.0)


## 通关越少 BOSS 越强；圣殿从 6 个维度累计。
func boss_power_scale() -> float:
	return 1.0 + maxf(0.0, 6.0 - float(cleared_count())) * 0.12


## 进圣殿：保留来源维度（用来决定玩家是谁/用哪套操作），记录通关。
func enter_temple(source_id: String) -> void:
	source_dimension = source_id
	in_temple = true
	mark_cleared(source_id)
	SceneRouter.go_to("res://scenes/temple/temple.tscn", 0.12)


func apply_to_player() -> void:
	GameState.max_health = BASE_MAX_HEALTH + max_health_bonus()
	GameState.health = GameState.max_health
	EventBus.player_health_changed.emit(GameState.health, GameState.max_health)


func leave_temple() -> void:
	in_temple = false


func reset() -> void:
	cleared.clear()
	temple_cleared = false
	in_temple = false
	source_dimension = ""
	_save()
	changed.emit()


func to_dict() -> Dictionary:
	return {"cleared": cleared.duplicate(), "temple_cleared": temple_cleared}


func from_dict(data: Dictionary) -> void:
	cleared.clear()
	temple_cleared = bool(data.get("temple_cleared", false))
	var saved: Variant = data.get("cleared", {})
	if saved is Dictionary:
		for id in (saved as Dictionary):
			if ABILITIES.has(str(id)) and bool((saved as Dictionary)[id]):
				cleared[str(id)] = true
	changed.emit()


func _dimension_name(id: String) -> String:
	var d := Dimensions.find(id)
	return str(d.get("name", id))


func _save() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(to_dict(), "\t"))
	file.close()


func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		from_dict(parsed)
