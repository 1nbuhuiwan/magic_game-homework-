extends Node
## 出战组合：一位主魔法师 + 一位祝福魔法师。
##
## **主魔法师**决定你的主属性：法术、属性抗性、以及三条数值的耐受宽度。
## **祝福魔法师**让你也能用那一系的攻击，但只有 0.8 倍威力。
## 代价是你也在吃它的自我推动 —— 拿火系祝福的冰法师，会一边结冰一边给自己升温。
##
## 两位法师**不同时出手**：默认只有主魔法师在打（用主属性），
## 按 TAB 切到祝福魔法师，才换成用副属性打。切回去再换回来。
##
## 正式版这里应该接角色解锁和存档，现在就是给测试用的。

signal loadout_changed(primary: MageData, blessing: MageData)
## 出战的那位换了。参数是"现在是谁 + 是不是祝福"。
signal active_changed(active: MageData, is_blessing: bool)

const MAGE_DIR := "res://resources/mages"
## 祝福魔法的威力倍率。同时作用于伤害和自我推动。
const BLESSING_POWER_SCALE := 0.8

var all: Array[MageData] = []

var primary: MageData = null
var blessing: MageData = null
var primary_index: int = -1
## -1 表示不带祝福。
var blessing_index: int = -1
## 当前出战的是不是祝福魔法师。TAB 切的就是它。
var active_is_blessing: bool = false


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
	# 换组合就回到主法师，不把上一局的姿态带过来。
	active_is_blessing = false
	_apply_tolerance()
	loadout_changed.emit(primary, blessing)
	active_changed.emit(active_mage(), active_is_blessing)


## 直接指定一位法师当主法师（维度主角走这条：它们不在 `all` 里）。
## 不走 `resources/mages/` 那套索引，所以也不会污染森林的选人列表。
func set_hero(data: MageData) -> void:
	if data == null:
		return
	primary = data
	primary_index = all.find(data)
	blessing = null
	blessing_index = -1
	active_is_blessing = false
	_apply_tolerance()
	loadout_changed.emit(primary, blessing)
	active_changed.emit(active_mage(), active_is_blessing)


## Tab：把主魔法师和祝福魔法师对调。
##
## 没带祝福时什么都不做 —— 主魔法师是必选项，不能换成"无"。
## 切的是"谁出手"，不是"谁是主法师"：
## 主法师永远决定抗性和耐受，祝福永远只拿 0.8 倍威力。
func toggle_active() -> bool:
	if blessing == null:
		return false
	active_is_blessing = not active_is_blessing
	active_changed.emit(active_mage(), active_is_blessing)
	return true


## 当前出手的那位法师。
func active_mage() -> MageData:
	if active_is_blessing and blessing != null:
		return blessing
	return primary


func active_spell() -> SpellData:
	var mage := active_mage()
	return mage.spell if mage != null else null


func active_element() -> int:
	var spell := active_spell()
	return spell.element if spell != null else Elements.Kind.NONE


## 当前出手的威力倍率。祝福打 0.8 折。
func active_power() -> float:
	return BLESSING_POWER_SCALE if active_is_blessing and blessing != null else 1.0


## 主法师的索引和祝福的索引，给存档用。
func to_dict() -> Dictionary:
	return {
		"primary_index": primary_index,
		"blessing_index": blessing_index,
		"active_is_blessing": active_is_blessing,
	}


func from_dict(data: Dictionary) -> void:
	if data.is_empty() or all.is_empty():
		return
	set_loadout(int(data.get("primary_index", 0)), int(data.get("blessing_index", -1)))
	# set_loadout 会把姿态重置成主法师，这里再把存档里的姿态接回来。
	active_is_blessing = bool(data.get("active_is_blessing", false)) and blessing != null
	active_changed.emit(active_mage(), active_is_blessing)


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
		# **导出成包之后这里会变成 "00_pyromancer.tres.remap"。**
		# Godot 打包时会把 .tres / .tscn / .gd 转成二进制格式，
		# 并在旁边放一个 <原名>.remap 指过去，所以目录里列出来的是 .remap。
		# 不剥掉这个后缀的话一个文件都匹配不上，Mage.all 就是空的 ——
		# 表现是选人界面整片空白（而且编辑器里完全正常，只有导出版会犯）。
		var clean_name := file_name.trim_suffix(".remap")
		if not clean_name.ends_with(".tres"):
			continue
		# load() 用原路径就行，引擎自己会走 remap。
		var res: Variant = load("%s/%s" % [MAGE_DIR, clean_name])
		if res is MageData:
			all.append(res)
		else:
			push_warning("法师文件格式不对：%s" % clean_name)
	# 一个都没读到的话，选人界面会是一整片空白 —— 那种失败太安静了，
	# 这里直接报出来。（导出版最容易栽在 .remap 上，见上面的注释。）
	if all.is_empty():
		push_error("一个法师都没读到，选人界面会是空的。检查 %s 里有没有 .tres。" % MAGE_DIR)
