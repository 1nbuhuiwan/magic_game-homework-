class_name Elements
extends RefCounted
## 属性表。
##
## 法术、怪物、数值推送统一从这里取，避免各处各写一份枚举最后对不上号。
## 每一种属性只负责"往哪个方向推哪条数值"，具体推多少由数值系统的模型决定。

enum Kind {
	NONE,    ## 无属性，不推动任何数值
	FIRE,    ## 温度 ↑
	WIND,    ## 温度 ↓
	ICE,     ## 湿度 ↓
	WATER,   ## 湿度 ↑
	DARK,    ## 精神 ↓
	ARCANE,  ## 秘法，无属性（但外观上是紫色的）
}

const NAMES := {
	Kind.NONE: "无",
	Kind.FIRE: "火",
	Kind.WIND: "风",
	Kind.ICE: "冰",
	Kind.WATER: "水",
	Kind.DARK: "暗",
	Kind.ARCANE: "秘法",
}

## 属性推动的是哪条生存数值（字符串要和 Survival 里的常量一致）。
const TARGET := {
	Kind.FIRE: "temperature",
	Kind.WIND: "temperature",
	Kind.ICE: "humidity",
	Kind.WATER: "humidity",
	Kind.DARK: "sanity",
}

## 推动方向：+1 往高推，-1 往低推。
const DIRECTION := {
	Kind.FIRE: 1.0,
	Kind.WIND: -1.0,
	Kind.ICE: -1.0,
	Kind.WATER: 1.0,
	Kind.DARK: -1.0,
}

## 属性相克表：EFFECTIVENESS[攻击方][防守方] = 倍率。
## 只写不是 1.0 的项，其余一律 1.0。
##
## 主循环是 火 → 冰 → 风 → 水 → 火（每个都被前一个克）。
## 另外火还克暗（火光驱散黑暗），暗克秘法（暗蚀纯粹）。
const EFFECTIVENESS := {
	Kind.FIRE: {Kind.ICE: 2.0, Kind.DARK: 1.5, Kind.FIRE: 0.5, Kind.WATER: 0.5},
	Kind.ICE: {Kind.WIND: 2.0, Kind.ICE: 0.5, Kind.FIRE: 0.5},
	Kind.WIND: {Kind.WATER: 2.0, Kind.WIND: 0.5, Kind.ICE: 0.5},
	Kind.WATER: {Kind.FIRE: 2.0, Kind.WATER: 0.5, Kind.WIND: 0.5},
	Kind.DARK: {Kind.ARCANE: 2.0, Kind.DARK: 0.5},
}

const STRONG_AT := 1.5
const WEAK_AT := 0.75


static func effectiveness(attacker: int, defender: int) -> float:
	var row: Dictionary = EFFECTIVENESS.get(attacker, {})
	return float(row.get(defender, 1.0))


## 给飘字和 HUD 用的短标签。
static func effectiveness_label(attacker: int, defender: int) -> String:
	var multiplier := effectiveness(attacker, defender)
	if multiplier >= STRONG_AT:
		return "克制"
	if multiplier <= WEAK_AT:
		return "被抗"
	return ""


## 克制/被抗时飘字用什么颜色。无相克关系返回 null。
static func effectiveness_color(attacker: int, defender: int) -> Variant:
	var multiplier := effectiveness(attacker, defender)
	if multiplier >= STRONG_AT:
		return Color(1.0, 0.84, 0.36)
	if multiplier <= WEAK_AT:
		return Color(0.62, 0.66, 0.78)
	return null


static func display_name(kind: int) -> String:
	return str(NAMES.get(kind, "无"))


## 这个属性会推动哪条数值，返回空串表示不推动。
static func target_stat(kind: int) -> String:
	return str(TARGET.get(kind, ""))


static func push_direction(kind: int) -> float:
	return float(DIRECTION.get(kind, 0.0))


## 给精灵和弹体用的染色。玩家不用查表就知道这是什么属性。
## 角色分件贴图放在 assets/sprites/char/<名字>/ 下。
const PALETTE := {
	Kind.FIRE: "fire",
	Kind.WIND: "wind",
	Kind.ICE: "ice",
	Kind.ARCANE: "arcane",
}


static func palette_name(kind: int) -> String:
	return str(PALETTE.get(kind, "arcane"))


## 界面用的属性主色（卡片边框、按钮、名字）。
static func ui_color(kind: int) -> Color:
	match kind:
		Kind.FIRE:
			return Color(0.86, 0.34, 0.25)
		Kind.ICE:
			return Color(0.45, 0.65, 0.88)
		Kind.WIND:
			return Color(0.38, 0.74, 0.66)
		Kind.DARK, Kind.ARCANE:
			return Color(0.46, 0.38, 0.7)
	return Color(0.62, 0.62, 0.68)


static func tint(kind: int) -> Color:
	match kind:
		Kind.FIRE:
			return Color(1.3, 0.7, 0.55)
		Kind.WIND:
			return Color(0.72, 0.98, 1.25)
		Kind.ICE:
			return Color(0.68, 0.85, 1.4)
		Kind.WATER:
			return Color(0.55, 0.78, 1.45)
		Kind.DARK:
			return Color(0.88, 0.6, 1.25)
		Kind.ARCANE:
			return Color(0.95, 0.88, 1.25)
	return Color.WHITE
