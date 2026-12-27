extends Node
## 维度。一个维度 = 一位主角 + 一套关卡。
##
## 维度共用一套关卡骨架（`dimension_level.tscn`），各自一位主角；
## 沙漠有自己的关卡脚本（`desert_level.tscn`：3 分钟 + 5 只机器人精英 + 大 BOSS），地图仍是旧的；
## 海洋是横向三段赛道的 `ocean_level.tscn`（海面 / 浅海 / 深海 + 克苏鲁大章鱼）。
## 污地 / 火山 / 冰川临时版复用 `dimension_level.tscn` 的 120 秒流程：30/60/90 秒各一只机器人精英，
## 倒计时后出 BOSS「铁骸巨像」，击败才清空并放圣殿门。
## 主角的玩法数值是**一个一个装**的：现在**森林（精灵）、沙漠（骷髅人）、
## 海洋（鲨鱼娘）、污地（泥人）**已经做完；火山（火焰人）/ 冰川（冰人）是基础版
## （无专属数值 / Q、关闭森林三条生存数值），远程攻击同样按 J 手动发射。
##
## 森林是唯一"还要选一个初始元素微精灵"的维度，见 `Mage`。

signal changed()

## 维度表。加一个维度就往这儿加一行，界面会自动多一个按钮。
##
##   flow  = "pick"     选完还要走选人流程（森林）
##   flow  = "straight" 直接进游戏（其余）
##   theme 见下面的 _build_world()：地面/天空/阳光的颜色 + 边界上摆什么贴图
##         （森林除外 —— 它是手摆的 main.tscn，不走这套）
const ALL := [
	{"id": "forest", "name": "森林", "hero": "精灵", "flow": "pick", "locked": false,
		"hue": Color(0.42, 0.80, 0.46), "desc": "参天树冠下，精灵守着第一片绿。",
		"theme": {"ground": Color(1, 1, 1), "sky": Color(0.07, 0.08, 0.11),
			"ambient": Color(0.55, 0.58, 0.72), "sun": Color(1, 1, 1),
			"sun_energy": 1.1, "prop": "", "props": 0, "enemies": []}},
	{"id": "desert", "name": "沙漠", "hero": "骷髅人", "flow": "straight", "locked": false,
		"hue": Color(0.88, 0.76, 0.44), "desc": "黄沙埋了旧王朝，骷髅人还在走。",
		"theme": {"ground": Color(1.0, 0.92, 0.64), "sky": Color(0.62, 0.50, 0.30),
			"ambient": Color(0.78, 0.70, 0.52), "sun": Color(1.0, 0.92, 0.72),
			"sun_energy": 1.25, "prop": "cactus", "props": 34,
			"enemies": [Elements.Kind.WIND, Elements.Kind.FIRE]}},
	{"id": "ocean", "name": "海洋", "hero": "鲨鱼娘", "flow": "straight", "locked": false,
		"hue": Color(0.38, 0.64, 0.92), "desc": "暗流与珊瑚之间，鲨鱼娘必须一直游。",
		"theme": {"ground": Color(0.86, 0.82, 0.66), "sky": Color(0.05, 0.22, 0.36),
			"ambient": Color(0.32, 0.52, 0.66), "sun": Color(0.72, 0.88, 1.0),
			"sun_energy": 0.9, "prop": "coral", "props": 30,
			"enemies": [Elements.Kind.WATER, Elements.Kind.ICE],
			"scenes": ["res://scenes/enemies/acid_spitter.tscn"]}},
	{"id": "swamp", "name": "污地", "hero": "泥人", "flow": "straight", "locked": false,
		"hue": Color(0.56, 0.52, 0.32), "desc": "浊水里站起一个泥人。",
		"theme": {"ground": Color(0.44, 0.47, 0.28), "sky": Color(0.12, 0.16, 0.13),
			"ambient": Color(0.38, 0.44, 0.34), "sun": Color(0.86, 0.92, 0.70),
			"sun_energy": 0.85, "prop": "mud_mound", "props": 30,
			"enemies": [Elements.Kind.WATER, Elements.Kind.DARK, Elements.Kind.FIRE]}},
	{"id": "volcano", "name": "火山", "hero": "火焰人", "flow": "straight", "locked": false,
		"hue": Color(0.92, 0.44, 0.24), "desc": "岩浆顺着山脊淌，火焰人在其中行走。",
		"theme": {"ground": Color(0.46, 0.30, 0.26), "sky": Color(0.26, 0.10, 0.09),
			"ambient": Color(0.56, 0.32, 0.26), "sun": Color(1.0, 0.62, 0.36),
			"sun_energy": 1.15, "prop": "lava_rock", "props": 32,
			"enemies": [Elements.Kind.FIRE, Elements.Kind.DARK]}},
	{"id": "glacier", "name": "冰川", "hero": "冰人", "flow": "straight", "locked": false,
		"hue": Color(0.62, 0.86, 0.95), "desc": "万年冰层之下，冰人还没醒。",
		"theme": {"ground": Color(0.82, 0.89, 0.95), "sky": Color(0.42, 0.58, 0.72),
			"ambient": Color(0.68, 0.80, 0.90), "sun": Color(0.88, 0.95, 1.0),
			"sun_energy": 1.0, "prop": "ice_spike", "props": 32,
			"enemies": [Elements.Kind.ICE, Elements.Kind.WIND]}},
	{"id": "temple", "name": "圣殿", "hero": "最终 BOSS", "flow": "straight", "locked": true,
		"hue": Color(0.95, 0.86, 0.55), "desc": "所有维度的尽头。最终 BOSS 在里面。",
		"theme": {"ground": Color(0.86, 0.84, 0.74), "sky": Color(0.14, 0.12, 0.16),
			"ambient": Color(0.62, 0.58, 0.52), "sun": Color(1.0, 0.95, 0.80),
			"sun_energy": 1.1, "prop": "", "props": 0, "enemies": []}},
]

## 每个维度的主角。数值写在代码里而不是 .tres ——
## 森林那两步选人扫的是 `resources/mages/*.tres`，写成 .tres 会多出 7 张卡片。
##   sprite  → assets/sprites/parts/<sprite>/ 的分件
##   element → 决定法术属性、属性相克、以及自己在吃哪种自我推动
## 2026-12-23 晚：角色伤害整体上调一档（沙漠/海洋难度同步下调，见 desert_level.gd / ocean_level.gd）。
const HEROES := {
	"desert": {"name": "骷髅人", "sprite": "skeleton", "desc": "被黄沙磨了两千年的骨架。",
		"element": Elements.Kind.WIND, "spell": "沙尘弹", "damage": 13.0,
		"cooldown": 0.62, "speed": 19.0, "push": {"humidity": -2.2},
		"resist": {Elements.Kind.WIND: 0.7, Elements.Kind.WATER: 1.35},
		"tolerance": {"humidity": 5.0, "temperature": -3.0}},
	"ocean": {"name": "鲨鱼娘", "sprite": "shark",
		"desc": "海水养出来的猎手。停下游动就会缺氧，酸水会烧穿她的腮。",
		"element": Elements.Kind.WATER, "spell": "潮涌弹", "damage": 14.0,
		"cooldown": 0.7, "speed": 18.0, "push": {},
		"resist": {Elements.Kind.WATER: 0.7, Elements.Kind.ICE: 1.3},
		"tolerance": {}},
	"swamp": {"name": "泥人", "sprite": "mud",
		"desc": "浊水泡出来的一坨。泥被打掉能吞回来，晒干了就只剩一把土。",
		"element": Elements.Kind.WATER, "spell": "泥浆弹", "damage": 16.0,
		"cooldown": 0.85, "speed": 17.0, "push": {"humidity": 2.0},
		"resist": {Elements.Kind.WATER: 0.65, Elements.Kind.FIRE: 1.3},
		"tolerance": {"humidity": 6.0, "sanity": 4.0}},
	"volcano": {"name": "火焰人", "sprite": "flame", "desc": "岩浆里走出来的东西，越烧越旺。",
		"element": Elements.Kind.FIRE, "spell": "熔火弹", "damage": 17.0,
		"cooldown": 0.7, "speed": 18.0, "push": {"temperature": 3.0},
		"resist": {Elements.Kind.FIRE: 0.6, Elements.Kind.ICE: 1.35},
		"tolerance": {"temperature": 7.0, "humidity": -3.0}},
	"glacier": {"name": "冰人", "sprite": "frost", "desc": "万年冰层里冻着的一块，会走。",
		"element": Elements.Kind.ICE, "spell": "霜锥弹", "damage": 14.0,
		"cooldown": 0.65, "speed": 18.5, "push": {"humidity": -2.4},
		"resist": {Elements.Kind.ICE: 0.6, Elements.Kind.FIRE: 1.35},
		"tolerance": {"temperature": -6.0, "humidity": 5.0}},
}

## 圣殿是终点：**通关任意一个维度（TempleProgress.cleared_count() >= 1）后解锁**，
## 解锁后可以直接从维度界面进（带已通关维度里排最后的那位主角）。见 is_locked()。
const TEMPLE_ID := "temple"
const DEFAULT_ID := "forest"

## 玩家选的维度。开局是森林。
var current_id: String = DEFAULT_ID

## 按维度造出来的主角（MageData），造一次就留着。
var _hero_cache: Dictionary = {}


func find(id: String) -> Dictionary:
	for d in ALL:
		if str(d["id"]) == id:
			return d
	return {}


func current() -> Dictionary:
	return find(current_id)


## 这个维度现在锁没锁。圣殿：通关任意一关（cleared_count >= 1）就解锁；其它读表里的 locked。
func is_locked(id: String) -> bool:
	var d := find(id)
	if d.is_empty():
		return true
	if id == TEMPLE_ID:
		return not TempleProgress.temple_unlocked()
	return bool(d.get("locked", false))


## 选中一个维度。锁着的选不了（返回空字典）。
func select(id: String) -> Dictionary:
	var d := find(id)
	if d.is_empty() or is_locked(id):
		return {}
	current_id = id
	changed.emit()
	return d


## 选完维度之后，还要不要再走选人流程。
func needs_hero_pick() -> bool:
	return str(current().get("flow", "straight")) == "pick"


## 这个维度"重开本关"该回哪个场景：森林回森林关卡，其余维度回通用维度关卡。
## 旧 2 分钟竞技场 main.tscn 保留作教学关，不再作为森林入口。
func level_scene() -> String:
	if current_id == DEFAULT_ID:
		return "res://scenes/forest/forest_level.tscn"
	if current_id == "desert":
		return "res://scenes/world/desert_level.tscn"
	if current_id == "ocean":
		return "res://scenes/world/ocean_level.tscn"
	if current_id == TEMPLE_ID:
		return "res://scenes/temple/temple.tscn"
	return "res://scenes/world/dimension_level.tscn"


## 这个维度的主角。森林返回 null —— 它的主角是选出来的，不是定死的。
##
## 数值写在 HEROES 里、这里现造成 Resource，所以不用建 .tres，
## 也就不会跑进森林那两步选人的卡片列表。
func hero_mage(id: String) -> MageData:
	if _hero_cache.has(id):
		return _hero_cache[id]
	var spec: Dictionary = HEROES.get(id, {})
	if spec.is_empty():
		return null
	var spell := SpellData.new()
	spell.display_name = str(spec["spell"])
	spell.description = str(spec["desc"])
	spell.element = int(spec["element"])
	spell.self_push = (spec["push"] as Dictionary).duplicate()
	spell.damage = float(spec["damage"])
	spell.cooldown = float(spec["cooldown"])
	spell.projectile_scene = load("res://scenes/spells/magic_bolt.tscn")
	spell.projectile_speed = float(spec["speed"])
	var hero := MageData.new()
	hero.display_name = str(spec["name"])
	hero.description = str(spec["desc"])
	hero.spell = spell
	hero.rig_sprite = str(spec["sprite"])
	hero.element_resistance = (spec["resist"] as Dictionary).duplicate()
	hero.tolerance_bonus = (spec["tolerance"] as Dictionary).duplicate()
	_hero_cache[id] = hero
	return hero


## 维度主题（地面/天空/阳光/边界摆件）。森林不走这套。
func theme() -> Dictionary:
	return current().get("theme", {})


## 界面上展示的主角名：森林固定 Sylwen（括号注明精灵），其余维度取表里的主角名。
func hero_display_name(id: String) -> String:
	if id == DEFAULT_ID:
		return "Sylwen（精灵）"
	return str(find(id).get("hero", id))


## 这个维度的主角 id（分件目录名，也是 `HeroStats.HERO_STATS` 的键）。
## 森林没有 —— 它的主角是玩家自己挑的法师。
func hero_sprite(id: String) -> String:
	var spec: Dictionary = HEROES.get(id, {})
	return "" if spec.is_empty() else str(spec.get("sprite", ""))


# ── 存档 ───────────────────────────────────────────────────────────────


func to_dict() -> Dictionary:
	return {"dimension": current_id}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	var id := str(data.get("dimension", DEFAULT_ID))
	if not find(id).is_empty():
		current_id = id
