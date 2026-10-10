extends Node
## 维度。一个维度 = 一位主角 + 一套关卡。
##
## 现在只有**森林**是真做过的（就是原来那套法师 + 第一关）。
## 其余维度的关卡和主角立绘都还没做 —— 选它们会**直接进游戏**占个位
## （不走选人流程），等各自的内容做出来再挂上去。
##
## 森林是唯一"要选两次角色"的维度：主法师 + 祝福法师，见 `Mage`。

signal changed()

## 维度表。加一个维度就往这儿加一行，界面会自动多一个按钮。
##   flow = "pick"     选完还要走选人流程（森林）
##   flow = "straight" 直接进游戏（其余）
const ALL := [
	{"id": "forest", "name": "森林", "hero": "精灵", "flow": "pick", "locked": false,
		"hue": Color(0.42, 0.80, 0.46), "desc": "参天树冠下，精灵守着第一片绿。"},
	{"id": "desert", "name": "沙漠", "hero": "骷髅人", "flow": "straight", "locked": false,
		"hue": Color(0.88, 0.76, 0.44), "desc": "黄沙埋了旧王朝，骷髅人还在走。"},
	{"id": "ocean", "name": "海洋", "hero": "食人鱼", "flow": "straight", "locked": false,
		"hue": Color(0.38, 0.64, 0.92), "desc": "暗流与珊瑚，食人鱼成群巡游。"},
	{"id": "swamp", "name": "沼泽", "hero": "泥人", "flow": "straight", "locked": false,
		"hue": Color(0.56, 0.52, 0.32), "desc": "浊水里站起一个泥人。"},
	{"id": "volcano", "name": "火山", "hero": "火焰人", "flow": "straight", "locked": false,
		"hue": Color(0.92, 0.44, 0.24), "desc": "岩浆顺着山脊淌，火焰人在其中行走。"},
	{"id": "glacier", "name": "冰川", "hero": "冰人", "flow": "straight", "locked": false,
		"hue": Color(0.62, 0.86, 0.95), "desc": "万年冰层之下，冰人还没醒。"},
	{"id": "sky", "name": "天空", "hero": "鸟人", "flow": "straight", "locked": false,
		"hue": Color(0.72, 0.80, 0.96), "desc": "浮岛踩着云，鸟人在云上盘旋。"},
	{"id": "dungeon", "name": "地下城", "hero": "鼠人", "flow": "straight", "locked": false,
		"hue": Color(0.62, 0.54, 0.68), "desc": "火把照不到底的走廊，鼠人挖了千年。"},
	{"id": "temple", "name": "圣殿", "hero": "最终 BOSS", "flow": "straight", "locked": true,
		"hue": Color(0.95, 0.86, 0.55), "desc": "所有维度的尽头。最终 BOSS 在里面。"},
]

## 圣殿是终点，不作为起点开放。
const TEMPLE_ID := "temple"
const DEFAULT_ID := "forest"

## 玩家选的维度。开局是森林。
var current_id: String = DEFAULT_ID


func find(id: String) -> Dictionary:
	for d in ALL:
		if str(d["id"]) == id:
			return d
	return {}


func current() -> Dictionary:
	return find(current_id)


## 选中一个维度。锁着的选不了（返回空字典）。
func select(id: String) -> Dictionary:
	var d := find(id)
	if d.is_empty() or bool(d.get("locked", false)):
		return {}
	current_id = id
	changed.emit()
	return d


## 选完维度之后，还要不要再走选人流程。
func needs_hero_pick() -> bool:
	return str(current().get("flow", "straight")) == "pick"


# ── 存档 ───────────────────────────────────────────────────────────────


func to_dict() -> Dictionary:
	return {"dimension": current_id}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	var id := str(data.get("dimension", DEFAULT_ID))
	if not find(id).is_empty():
		current_id = id
