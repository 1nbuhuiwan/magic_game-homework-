extends Node
## 出战组合：一位主魔法师 + 一位祝福魔法师。
##
## **主魔法师**决定你的主属性：法术、属性抗性、以及三条数值的耐受宽度。
## **祝福魔法师**让你也能用那一系的攻击，但只有 0.8 倍威力。
## 代价是你也在吃它的自我推动 —— 拿火系祝福的冰法师，会一边结冰一边给自己升温。
##
## 正式版这里应该接角色解锁和存档，现在就是给测试用的。

signal loadout_changed(primary: MageData, blessing: MageData)

const MAGE_DIR := "res://resources/mages"
## 祝福魔法的威力倍率。同时作用于伤害和自我推动。
const BLESSING_POWER_SCALE := 0.8

var all: Array[MageData] = []

var primary: MageData = null
var blessing: MageData = null
var primary_index: int = -1
## -1 表示不带祝福。
var blessing_index: int = -1


func _ready() -> void:
	_load_all()
	if not all.is_empty():
		# 不经过菜单直接运行 main.tscn 时的兜底组合。
		set_loadout(0, -1)


## blessing_index 传 -1 表示不携带祝福。
func set_loadout(p_primary: int, p_blessing: int) -> void:
	if all.is_empty():
		return
	primary_index = posmod(p_primary, all.size())
	primary = all[primary_index]
	if p_blessing >= 0 and p_blessing < all.size():
		blessing_index = p_blessing
		blessing = all[blessing_index]
	else:
		blessing_index = -1
		blessing = null
	_apply_tolerance()
	loadout_changed.emit(primary, blessing)


## Tab：把主魔法师和祝福魔法师对调。
##
## 没带祝福时什么都不做 —— 主魔法师是必选项，不能换成"无"。
func swap() -> void:
	if all.is_empty() or blessing_index < 0:
		return
	var previous_primary := primary_index
	set_loadout(blessing_index, previous_primary)


## 抗性只取主法师的 —— 祝福是"能打"，不是"能扛"。
func resistance_for(element: int) -> float:
	return primary.resistance_for(element) if primary != null else 1.0


func primary_spell() -> SpellData:
	return primary.spell if primary != null else null


## 主魔法师的属性。属性相克要用它判断敌人是不是克你。
func primary_element() -> int:
	return primary.spell.element if primary != null and primary.spell != null else Elements.Kind.NONE


func blessing_spell() -> SpellData:
	return blessing.spell if blessing != null else null


## 组合的一句话摘要，给 HUD 和菜单用。
func loadout_summary() -> String:
	var head := primary.display_name if primary != null else "无"
	if blessing == null:
		return "%s（无祝福）" % head
	return "%s ＋ 祝福 %s" % [head, blessing.display_name]


## 换主法师时重算所有数值的耐受加成。
func _apply_tolerance() -> void:
	for stat: SurvivalStat in Survival.stats.values():
		stat.tolerance_bonus = 0.0
	if primary == null:
		return
	for stat_id in primary.tolerance_bonus:
		var stat := Survival.get_stat(str(stat_id))
		if stat != null:
			stat.tolerance_bonus = primary.tolerance_for(str(stat_id))


## 文件名带数字前缀，保证加载顺序稳定（00 是默认法师）。
func _load_all() -> void:
	var dir := DirAccess.open(MAGE_DIR)
	if dir == null:
		push_warning("法师目录不存在：%s" % MAGE_DIR)
		return
	var file_names := dir.get_files()
	file_names.sort()
	for file_name in file_names:
		if not file_name.ends_with(".tres"):
			continue
		var res: Variant = load("%s/%s" % [MAGE_DIR, file_name])
		if res is MageData:
			all.append(res)
		else:
			push_warning("法师文件格式不对：%s" % file_name)
