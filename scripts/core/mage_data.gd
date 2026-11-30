class_name MageData
extends Resource
## 一位可选的魔法师。
##
## 差异不在数值大小，而在"怕什么、不怕什么"：
## element_resistance 决定挨属性打时吃几成，tolerance_bonus 决定哪条数值的安全区更宽。
## 再加一条：每位法师的法术会以不同方式推动自己，这是玩法差异的主要来源。

@export var display_name: String = "无名法师"
@export_multiline var description: String = ""
@export var spell: SpellData
@export var sprite_tint: Color = Color.WHITE
## 分件美术的目录名：`assets/sprites/parts/<rig_sprite>/`。
## 留空 = 按法术属性取（fire / ice / wind / arcane），也就是法师那四位。
## 维度主角填自己的名字，比如 "skeleton"。
@export var rig_sprite: String = ""

@export_group("选择界面展示")
## 卡片上的三个数值和三个专属技能名。技能名只是展示，效果还没做。
@export var attack: int = 60
@export var defense: int = 60
@export var speed: int = 60
@export var skill_names: PackedStringArray = []

## 属性抗性：Elements.Kind -> 倍率。0.6 = 只吃六成，1.35 = 多吃三成五。
@export var element_resistance: Dictionary = {}

## 数值耐受加成：stat_id -> 额外半宽。可以为负，表示这条数值你更脆。
@export var tolerance_bonus: Dictionary = {}


func resistance_for(element: int) -> float:
	return float(element_resistance.get(element, 1.0))


func tolerance_for(stat_id: String) -> float:
	return float(tolerance_bonus.get(stat_id, 0.0))


## 给 HUD 用的一句话摘要。
func summary() -> String:
	var parts: PackedStringArray = []
	for stat_id in tolerance_bonus:
		var bonus := float(tolerance_bonus[stat_id])
		if is_zero_approx(bonus):
			continue
		parts.append("%s耐受 %s%d" % [_stat_label(stat_id), "+" if bonus > 0.0 else "−", int(abs(bonus))])
	var spell_name := spell.display_name if spell != null else "无"
	return "%s · %s" % [spell_name, "  ".join(parts)]


static func _stat_label(stat_id: String) -> String:
	match stat_id:
		"temperature":
			return "温度"
		"humidity":
			return "湿度"
		"sanity":
			return "精神"
	return stat_id
