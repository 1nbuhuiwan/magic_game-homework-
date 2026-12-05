extends Node
## 森林的元素微精灵加护。
##
## 旧版的“主法师 + 祝福法师”整条链已经删除：
##   开局只选一个**初始元素微精灵**，它决定 J 的元素攻击；
##   其余元素在关卡里的**殿堂**获取，作为被动加护（抗性 + 数值耐受）。
## 沙漠/海洋/污地/火山/冰川的维度主角仍通过 set_hero() 使用同一份数据，
## 但它们不会进入森林的微精灵列表。

signal loadout_changed(primary: MageData)
signal acquired_changed(primary: MageData, acquired: Array)
## TAB 切换当前出战加护时发出。
signal active_changed(active: MageData)

const MAGE_DIR := "res://resources/mages"

var all: Array[MageData] = []

## 当前初始元素（森林）或维度主角。
var primary: MageData = null
var primary_index: int = -1
## 当前出战加护（TAB 切换）；初始等于开局选的元素。
var active: MageData = null
var active_index: int = -1
## 已获得的元素下标（含初始元素）。
var acquired: Array[int] = []


func _ready() -> void:
	_load_all()
	if not all.is_empty():
		# 不经过开局界面直接运行关卡时的兜底：默认第一只微精灵。
		set_loadout(0)


## 森林开局：选一个初始元素微精灵。其他元素由殿堂 acquire() 加入。
func set_loadout(p_primary: int) -> void:
	if all.is_empty():
		return
	primary_index = posmod(p_primary, all.size())
	primary = all[primary_index]
	active = primary
	active_index = primary_index
	acquired = [primary_index]
	_apply_tolerance()
	loadout_changed.emit(primary)
	acquired_changed.emit(primary, acquired_data())
	active_changed.emit(active)


## 维度主角专用：不走森林微精灵列表。
func set_hero(data: MageData) -> void:
	if data == null:
		return
	primary = data
	primary_index = -1
	active = data
	active_index = -1
	acquired.clear()
	_apply_tolerance()
	loadout_changed.emit(primary)
	acquired_changed.emit(primary, [])
	active_changed.emit(active)


## 殿堂获得一个元素微精灵的加护。重复获取返回 false。
func acquire(index: int) -> bool:
	if index < 0 or index >= all.size():
		return false
	if index in acquired:
		return false
	acquired.append(index)
	if active == null:
		active = primary
		active_index = primary_index
	_apply_tolerance()
	acquired_changed.emit(primary, acquired_data())
	return true


func is_acquired(index: int) -> bool:
	return index in acquired


## 除初始元素外，已经获得的殿堂加护。
func acquired_data() -> Array:
	var out: Array = []
	for i in acquired:
		if i >= 0 and i < all.size() and i != primary_index:
			out.append(all[i])
	return out


func active_mage() -> MageData:
	return active if active != null else primary


## TAB：在已获得的加护（含初始）之间循环切换。
func cycle_active() -> void:
	if acquired.size() <= 1:
		return
	var current := acquired.find(active_index)
	if current < 0:
		current = 0
	active_index = acquired[(current + 1) % acquired.size()]
	active = all[active_index]
	active_changed.emit(active)


func active_spell() -> SpellData:
	var mage := active_mage()
	return mage.spell if mage != null else null


func active_element() -> int:
	var spell := active_spell()
	return spell.element if spell != null else Elements.Kind.NONE


## 现在没有“祝福 0.8 倍”了；保留接口让旧调用方行为一致。
func active_power() -> float:
	return 1.0


func primary_spell() -> SpellData:
	return primary.spell if primary != null else null


func primary_element() -> int:
	return primary.spell.element if primary != null and primary.spell != null else Elements.Kind.NONE


## 初始元素 + 已获得加护里，对某属性最好的抗性（最低倍率）。
func resistance_for(element: int) -> float:
	var best := 1.0
	for data in _all_active_data():
		if data != null:
			best = minf(best, data.resistance_for(element))
	return best


## 组合的一句话摘要，给 HUD 用。
func loadout_summary() -> String:
	var names: Array[String] = []
	if primary != null:
		names.append(primary.display_name)
	for data in acquired_data():
		if data != null:
			names.append(data.display_name)
	return " ＋ ".join(names)


## 存档：只存初始元素下标和已获得列表；旧的 blessing_index 会被忽略。
func to_dict() -> Dictionary:
	return {
		"primary_index": primary_index,
		"active_index": active_index,
		"acquired": acquired.duplicate(),
	}


func from_dict(data: Dictionary) -> void:
	if data.is_empty() or all.is_empty():
		return
	# 维度主角走 set_hero()：primary_index = -1，读档时必须保留现场，
	# 否则 posmod(-1) 会环绕成"最后一只微精灵"，主元素/抗性/法术全错位（审查 S6）。
	if int(data.get("primary_index", 0)) < 0:
		return
	primary_index = posmod(int(data.get("primary_index", 0)), all.size())
	primary = all[primary_index]
	acquired = [primary_index]
	var saved: Variant = data.get("acquired", [])
	if saved is Array:
		for value in (saved as Array):
			var i := int(value)
			if i >= 0 and i < all.size() and not i in acquired:
				acquired.append(i)
	active_index = int(data.get("active_index", primary_index))
	if not active_index in acquired:
		active_index = primary_index
	active = all[active_index]
	_apply_tolerance()
	loadout_changed.emit(primary)
	acquired_changed.emit(primary, acquired_data())
	active_changed.emit(active)


func _all_active_data() -> Array:
	var out: Array = []
	if primary != null:
		out.append(primary)
	for data in acquired_data():
		out.append(data)
	return out


## 初始元素和殿堂加护一起算耐受；旧版只算主法师。
func _apply_tolerance() -> void:
	for stat: SurvivalStat in Survival.stats.values():
		stat.tolerance_bonus = 0.0
	for data in _all_active_data():
		if data == null:
			continue
		for stat_id in data.tolerance_bonus:
			var stat := Survival.get_stat(str(stat_id))
			if stat != null:
				stat.tolerance_bonus += data.tolerance_for(str(stat_id))


## 文件名带数字前缀，保证加载顺序稳定（00 是默认元素）。
func _load_all() -> void:
	var dir := DirAccess.open(MAGE_DIR)
	if dir == null:
		push_warning("微精灵目录不存在：%s" % MAGE_DIR)
		return
	var file_names := dir.get_files()
	file_names.sort()
	for file_name in file_names:
		var clean_name := file_name.trim_suffix(".remap")
		if not clean_name.ends_with(".tres"):
			continue
		var res: Variant = load("%s/%s" % [MAGE_DIR, clean_name])
		if res is MageData:
			all.append(res)
		else:
			push_warning("微精灵文件格式不对：%s" % clean_name)
	if all.is_empty():
		push_error("一个微精灵都没读到，开局界面会是空的。检查 %s 里有没有 .tres。" % MAGE_DIR)
