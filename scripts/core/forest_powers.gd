extends Node
## 森林的四种自然力量（四处魔法殿堂给的）。
##
## 原文（飞书《森林.docx》）：树 / 河 / 动物 / 秘法，集齐四种才能进圣殿。
## 这里只存"有没有"，具体效果由各系统自己查：
##   tree   → 靠近树木缓慢回血（player.gd 每帧查）
##   river  → 预留：可召一条河（下一轮接技能）
##   beast  → 预留：召唤兽灵
##   arcane → 法术伤害 +15%（player_spell_caster.power_scale）
##
## 存档：跟 GameState 一起进档（save_system 会序列化所有单例的 to_dict）。

signal power_granted(id: String)

const ALL := ["tree", "river", "beast", "arcane"]
const NAMES := {
	"tree": "树木的青睐", "river": "河流的力量", "beast": "动物的伙伴", "arcane": "秘法的原卷",
}

var owned: Array[String] = []


func reset() -> void:
	owned.clear()


func grant(id: String) -> bool:
	if not ALL.has(id) or owned.has(id):
		return false
	owned.append(id)
	power_granted.emit(id)
	return true


func has(id: String) -> bool:
	return owned.has(id)


func count() -> int:
	return owned.size()


func all_collected() -> bool:
	return owned.size() >= ALL.size()


func to_dict() -> Dictionary:
	return {"owned": owned.duplicate()}


func from_dict(data: Dictionary) -> void:
	owned.clear()
	var saved: Variant = data.get("owned", [])
	if saved is Array:
		for v in (saved as Array):
			var id := str(v)
			if ALL.has(id) and not owned.has(id):
				owned.append(id)
