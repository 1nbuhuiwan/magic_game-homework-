extends Node
## 维度。一个维度 = 一位主角 + 一套关卡。
##
## 九个维度共用一套关卡骨架（`dimension_level.tscn`），各自一位主角。
## 主角的玩法数值是**一个一个装**的：现在**森林（精灵）、沙漠（骷髅人）、
## 海洋（鲨鱼娘）、污地（泥人）**已经做完；其余维度进去是基础版
## （活满 2 分钟、怪一直刷），不走选人流程，等各自内容做出来再挂上去。
##
## 森林是唯一"要选两次角色"的维度：主法师 + 祝福法师，见 `Mage`。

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
	{"id": "sky", "name": "天空", "hero": "鸟人", "flow": "straight", "locked": false,
		"hue": Color(0.72, 0.80, 0.96), "desc": "浮岛踩着云，鸟人在云上盘旋。",
		"theme": {"ground": Color(0.88, 0.90, 0.96), "sky": Color(0.38, 0.58, 0.86),
			"ambient": Color(0.76, 0.82, 0.94), "sun": Color(1.0, 0.98, 0.90),
			"sun_energy": 1.2, "prop": "cloud_pillar", "props": 30,
			"enemies": [Elements.Kind.WIND, Elements.Kind.ARCANE]}},
	{"id": "dungeon", "name": "地下城", "hero": "鼠人", "flow": "straight", "locked": false,
		"hue": Color(0.62, 0.54, 0.68), "desc": "火把照不到底的走廊，鼠人挖了千年。",
		"theme": {"ground": Color(0.62, 0.58, 0.64), "sky": Color(0.05, 0.05, 0.07),
			"ambient": Color(0.40, 0.37, 0.44), "sun": Color(0.95, 0.76, 0.54),
			"sun_energy": 1.0, "prop": "bone_pile", "props": 30,
			"enemies": [Elements.Kind.DARK, Elements.Kind.WATER]}},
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
const HEROES := {
	"desert": {"name": "骷髅人", "sprite": "skeleton", "desc": "被黄沙磨了两千年的骨架。",
		"element": Elements.Kind.WIND, "spell": "沙尘弹", "damage": 11.0,
		"cooldown": 0.62, "speed": 19.0, "push": {"humidity": -2.2},
		"resist": {Elements.Kind.WIND: 0.7, Elements.Kind.WATER: 1.35},
		"tolerance": {"humidity": 5.0, "temperature": -3.0}},
	"ocean": {"name": "鲨鱼娘", "sprite": "shark",
		"desc": "海水养出来的猎手。停下游动就会缺氧，酸水会烧穿她的腮。",
		"element": Elements.Kind.WATER, "spell": "潮涌弹", "damage": 12.0,
		"cooldown": 0.7, "speed": 18.0, "push": {},
		"resist": {Elements.Kind.WATER: 0.7, Elements.Kind.ICE: 1.3},
		"tolerance": {}},
	"swamp": {"name": "泥人", "sprite": "mud",
		"desc": "浊水泡出来的一坨。泥被打掉能吞回来，晒干了就只剩一把土。",
		"element": Elements.Kind.WATER, "spell": "泥浆弹", "damage": 13.0,
		"cooldown": 0.85, "speed": 17.0, "push": {"humidity": 2.0},
		"resist": {Elements.Kind.WATER: 0.65, Elements.Kind.FIRE: 1.3},
		"tolerance": {"humidity": 6.0, "sanity": 4.0}},
	"volcano": {"name": "火焰人", "sprite": "flame", "desc": "岩浆里走出来的东西，越烧越旺。",
		"element": Elements.Kind.FIRE, "spell": "熔火弹", "damage": 14.0,
		"cooldown": 0.7, "speed": 18.0, "push": {"temperature": 3.0},
		"resist": {Elements.Kind.FIRE: 0.6, Elements.Kind.ICE: 1.35},
		"tolerance": {"temperature": 7.0, "humidity": -3.0}},
	"glacier": {"name": "冰人", "sprite": "frost", "desc": "万年冰层里冻着的一块，会走。",
		"element": Elements.Kind.ICE, "spell": "霜锥弹", "damage": 12.0,
		"cooldown": 0.65, "speed": 18.5, "push": {"humidity": -2.4},
		"resist": {Elements.Kind.ICE: 0.6, Elements.Kind.FIRE: 1.35},
		"tolerance": {"temperature": -6.0, "humidity": 5.0}},
	"sky": {"name": "鸟人", "sprite": "bird", "desc": "云上盘旋的羽族，落地只是为了捕食。",
		"element": Elements.Kind.WIND, "spell": "翔空弹", "damage": 10.0,
		"cooldown": 0.52, "speed": 21.0, "push": {"temperature": -2.4},
		"resist": {Elements.Kind.WIND: 0.65, Elements.Kind.DARK: 1.3},
		"tolerance": {"temperature": -5.0, "sanity": 4.0}},
	"dungeon": {"name": "鼠人", "sprite": "rat", "desc": "在火把照不到的地方挖了千年。",
		"element": Elements.Kind.DARK, "spell": "暗影弹", "damage": 13.5,
		"cooldown": 0.78, "speed": 19.0, "push": {"sanity": -3.0},
		"resist": {Elements.Kind.DARK: 0.6, Elements.Kind.ARCANE: 1.3},
		"tolerance": {"sanity": 7.0, "temperature": -3.0}},
}

## 圣殿是终点，不作为起点开放。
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


## 这个维度"重开本关"该回哪个场景：森林回 main.tscn，其余维度回通用维度关卡。
## 死亡结算的"回到小镇/重开本关"按钮读它 —— 不然海洋死了会被丢回森林。
func level_scene() -> String:
	return "res://scenes/main.tscn" if current_id == DEFAULT_ID \
			else "res://scenes/world/dimension_level.tscn"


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
