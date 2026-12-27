extends Node
## 魔法书系统。
##
## 36 本魔法书，每本有自己的等级（I/II/III，数字越小越强）和属性。
## 每本还能升星：**0 星起步，最多 3 星**。星级越高，效果越强、副作用越小。
##
## 把所有书按"流派"归类实现，36 本其实是 9 种流派 × 不同数值，
## 这样加新书只要往表里加一行，不用写新逻辑。

signal changed()
## 转盘转过一格。HUD 用它决定要不要播过渡动画。
signal rotated()

## 效果流派
enum Arch {
	PROJECTILE,     ## 朝最近敌人发射弹体
	NOVA,           ## 以自己为中心炸一圈
	GLOBAL_BURST,   ## 打全场
	AURA,           ## 身周持续伤害
	SLOW_FIELD,     ## 身周持续减速
	SHIELD,         ## 受伤时吸收
	STAT_BUFF,      ## 被动加属性
	ON_KILL,        ## 击杀时回复
	MULTI_MOD,      ## 改造主法术
}

const MAX_EQUIP := 6
const MAX_STAR := 3
const HitBurst := preload("res://scripts/fx/hit_burst.gd")

## 一件东西要么是魔法书（可反复放、有冷却），要么是魔法卷轴（一次性）。
enum Kind { BOOK, SCROLL }
## 卷轴还分两种：
##   PLAIN   —— 普通卷轴，只能在背包里撕开用一次。
##   BLESSED —— 祝福卷轴，除了能用，还能插进法器（占 E 键那一格）。
enum ScrollKind { NONE, PLAIN, BLESSED }

## 卷轴名单。**不在这个名单里的一律是魔法书。**
##
## 这是"哪些东西算卷轴"的固定事实（13 本书 + 14 张卷轴），
## 不随玩家的选择变化 —— 玩家能改的只是"其中哪几张算祝福卷轴"。
const SCROLL_IDS := [
	# 攻击、护盾这类
	"chain_lightning", "poison_cloud", "flame_cloak", "static_field",
	"stone_shield", "frost_armor", "tide_pulse", "minor_shield",
	# 被动类，默认算祝福
	"greed", "calm", "insulation", "dry_ward", "vitality", "focus",
]

## 祝福卷轴的**默认**划分（2026-10-08 定的）：被动那 6 张。
## 它们的效果本来就是"往好处加一点"，做成能插在法器上的一次性祝福正合适。
## 玩家可以在背包里「编辑祝福卷轴」界面自行增删，改完存进存档。
const DEFAULT_BLESSED := [
	"greed", "calm", "insulation", "dry_ward", "vitality", "focus",
]

## 当前哪些卷轴算祝福卷轴（玩家可增删，会存档）。核心数据，别直接改，
## 走 set_blessed()，那样才会广播 changed 让界面和法杖跟着更新。
var blessed: Array[String] = []

## 星级带来的变化：每星 +45% 威力、副作用 -28%
const POWER_PER_STAR := 0.45
const SIDE_REDUCE_PER_STAR := 0.28

## id -> { name, tier, element, arch, power, cooldown, side_stat, side_amount }
var books: Dictionary = {}
## 背包里的书 id（测试阶段装全部）
var owned: Array[String] = []
## 背包里的卷轴：id -> 张数。测试阶段每种给 1 张。
var scroll_bag: Dictionary = {}
## 已装备的 6 格，空位是 ""
var equipped: Array[String] = []
## 出战的是哪一格。右下角那个转盘转的就是它。
var active_slot: int = 0
## 法器（法杖）上的卷轴槽。插上就是**插着**，用法器放它不会消耗掉。
## 空字符串 = 这个槽空着。
var weapon_scrolls: Array[String] = []
## 已经撕开过的被动卷轴攒下的永久加成：加成型别 -> 累计值。
## 被动魔法书是"装着就生效"，被动卷轴是"撕一次永久生效"，后者记在这里。
var scroll_bonus: Dictionary = {}

## 法器（法杖）。目前只有一把，以后可以多几把。
const STAFF := {
	"id": "apprentice_staff",
	"name": "学徒法杖",
	"desc": "杖头嵌着一颗引路的晶石。祝福卷轴能插进杖身。",
}
## 法杖上有几个卷轴槽
const WEAPON_SLOTS := 3
## id -> 星级
var stars: Dictionary = {}
## id -> 剩余冷却
var cooldowns: Dictionary = {}

var _player: Node3D = null
var _aura_timer: float = 0.0
## 领域类触发后的剩余持续时间（id -> 秒）
var active: Dictionary = {}
## 被护法偷走/寄生的法术：id → 剩余秒数（>0 时不能用）。
var silenced: Dictionary = {}

## 领域类一次触发持续多久
const FIELD_DURATION := 6.0

## 被动类魔法书加什么。kind 是加成类型，值是每星给的量。
const BUFFS := {
	"haste": ["speed", 0.12],
	"vitality": ["health", 0.15],
	"focus": ["mana", 0.25],
	"greed": ["xp", 0.20],
	"magnet": ["xp", 0.10],
	"calm": ["sanity", 0.6],
	"insulation": ["temperature", 0.6],
	"dry_ward": ["humidity", 0.6],
}


func _ready() -> void:
	_build()
	reset()


## 新开一局：书、卷轴、星级、冷却全部清回初始状态。
## 以前没有这个函数，`GameState.reset_all()` 也不碰 SpellBook →
## 「新游戏」会继承上一局撕卷轴攒的永久加成与星级（审查 M3）。
func reset() -> void:
	# 祝福卷轴默认就是那 6 张被动卷轴；读档时 from_dict() 会覆盖掉。
	blessed.clear()
	for sid in DEFAULT_BLESSED:
		blessed.append(sid)
	owned.clear()
	scroll_bag.clear()
	stars.clear()
	cooldowns.clear()
	active.clear()
	scroll_bonus.clear()
	for k in books.keys():
		var id := str(k)
		if not is_scroll(id):
			owned.append(id)
		else:
			scroll_bag[id] = 1          # 测试阶段每种卷轴给一张
	equipped.resize(MAX_EQUIP)
	equipped.fill("")
	active_slot = 0
	# 法杖上的卷轴槽（插着不消耗）
	weapon_scrolls.resize(WEAPON_SLOTS)
	weapon_scrolls.fill("")
	# 测试阶段先给 3 张祝福卷轴，方便直接看到"插在法杖上"的样子
	scroll_bag["vitality"] = 1
	scroll_bag["focus"] = 1
	scroll_bag["insulation"] = 1
	# 表里已经删掉的书，装备栏里也不能留着
	discard_unknown_equipped()
	changed.emit()


# ── 书 / 卷轴 的区分 ───────────────────────────────────────────────────


func is_scroll(id: String) -> bool:
	return SCROLL_IDS.has(id)


func kind_of(id: String) -> int:
	return Kind.SCROLL if is_scroll(id) else Kind.BOOK


func scroll_kind(id: String) -> int:
	if not SCROLL_IDS.has(id):
		return ScrollKind.NONE
	return ScrollKind.BLESSED if id in blessed else ScrollKind.PLAIN


## 能插进法器的只有祝福卷轴。
func is_blessed(id: String) -> bool:
	return id in blessed


## 普通卷轴 = 是卷轴、但没被祝过福。只有它能装进装备栏，按 K 手动放。
## 祝福卷轴走的是"绑在法器上"那条线，不上装备栏。
func is_plain_scroll(id: String) -> bool:
	return is_scroll(id) and not is_blessed(id)


## 全部卷轴 id（不分普通/祝福），按固定名单顺序，给「编辑祝福卷轴」界面用。
func all_scroll_ids() -> Array[String]:
	var out: Array[String] = []
	for sid in SCROLL_IDS:
		out.append(str(sid))
	return out


## 当前的祝福卷轴 id（有货没货都算），按名单顺序。
func blessed_ids() -> Array[String]:
	var out: Array[String] = []
	for sid in SCROLL_IDS:
		if sid in blessed:
			out.append(str(sid))
	return out


## 玩家勾选"这张算祝福卷轴"。回写并立刻广播，法杖/背包跟着更新。
##
## 取消祝福时，如果它正插在法杖上，要先拔回背包 ——
## 不然会留一根"普通卷轴"占着法器，那是非法状态。
func set_blessed(id: String, on: bool) -> bool:
	if not SCROLL_IDS.has(id):
		return false
	var has := id in blessed
	if on == has:
		return false
	if on:
		blessed.append(id)
	else:
		blessed.erase(id)
		for i in weapon_scrolls.size():
			if weapon_scrolls[i] == id:
				detach_scroll(i)
	changed.emit()
	return true


## 全部是魔法书的 id（按等级排），给背包左半边用。
func book_ids() -> Array[String]:
	var out: Array[String] = []
	for id in owned:
		if not is_scroll(id):
			out.append(id)
	return out


## 背包里的卷轴 id（有货的），给背包右半边用。
func scroll_ids() -> Array[String]:
	var out: Array[String] = []
	for id in scroll_bag:
		if int(scroll_bag[id]) > 0:
			out.append(str(id))
	out.sort()
	return out


func scroll_count(id: String) -> int:
	return int(scroll_bag.get(id, 0))


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		return

	for id in cooldowns.keys():
		cooldowns[id] = maxf(0.0, cooldowns[id] - delta)

	# 魔法书**不自动放**，全部靠长按 R 出转盘手动触发。
	# 自动的只有主法术（player_spell_caster 那套）。
	# 领域类触发后进入持续状态，这里倒计时。
	for id in active.keys():
		active[id] = maxf(0.0, active[id] - delta)

	# 静心/保温/除湿：持续把对应数值往中性拉
	for kind in ["sanity", "temperature", "humidity"]:
		var amount := bonus(kind)
		if amount > 0.0:
			var stat := Survival.get_stat(kind)
			if stat != null:
				Survival.push(kind, (stat.neutral - stat.value) * amount * delta * 0.6)

	# 领域流派：每 0.4 秒结算一次
	_aura_timer -= delta
	if _aura_timer <= 0.0:
		_aura_timer = 0.4
		_tick_fields(0.4)


# ── 对外接口 ───────────────────────────────────────────────────────────

## 被动加成总和。消费方（玩家、GameState）乘上去就行。
## 每星再加一份，所以 3 星是 4 倍效果。
func bonus(kind: String) -> float:
	var total := 0.0
	for id in equipped:
		if id == "" or not BUFFS.has(id):
			continue
		# 装备栏里的卷轴是"备着待放"的一次性道具，不算被动加成；
		# 被动加成要么来自装着的魔法书，要么来自法器上附着的祝福卷轴。
		if is_scroll(id):
			continue
		var row: Array = BUFFS[id]
		if row[0] != kind:
			continue
		total += float(row[1]) * float(star_of(id) + 1)
	# 撕开过的被动卷轴：那是一次性的永久加成，不留痕迹就白撕了
	total += float(scroll_bonus.get(kind, 0.0))
	# 插在法杖上的被动祝福卷轴：插着就一直生效，拔掉才没
	total += _staff_bonus(kind)
	return total


func star_of(id: String) -> int:
	return int(stars.get(id, 0))


## 存档用：装了哪六本 + 每本几星。背包是全解锁的测试状态，不用存。
func to_dict() -> Dictionary:
	return {
		"equipped": equipped.duplicate(),
		"stars": stars.duplicate(),
		"scroll_bag": scroll_bag.duplicate(),
		"blessed": blessed.duplicate(),
		"weapon_scrolls": weapon_scrolls.duplicate(),
		"active_slot": active_slot,
		"scroll_bonus": scroll_bonus.duplicate(),
	}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	# 祝福卷轴划分先读 —— 后面判断"这张能不能装备/能不能上法器"都要用它。
	# 老存档没有这一项，就用默认那 6 张。
	blessed.clear()
	var saved_blessed: Variant = data.get("blessed", null)
	if saved_blessed is Array:
		for key in (saved_blessed as Array):
			var bid := str(key)
			if SCROLL_IDS.has(bid):
				blessed.append(bid)
	else:
		for sid in DEFAULT_BLESSED:
			blessed.append(sid)
	var saved_equipped: Variant = data.get("equipped", null)
	if saved_equipped is Array:
		var list: Array = saved_equipped
		equipped.resize(MAX_EQUIP)
		equipped.fill("")
		for i in mini(list.size(), MAX_EQUIP):
			var id := str(list[i]) if list[i] != null else ""
			# 装备栏放的是魔法书，或者**普通**卷轴（祝福卷轴走法器那条线）。
			equipped[i] = id if (books.has(id) and not is_blessed(id)) else ""
	stars.clear()
	var saved_stars: Variant = data.get("stars", null)
	if saved_stars is Dictionary:
		for key in (saved_stars as Dictionary).keys():
			var id := str(key)
			if books.has(id):
				stars[id] = clampi(int((saved_stars as Dictionary)[key]), 0, MAX_STAR)
	# 老存档里可能有后来被删掉的书，装着的要清掉
	discard_unknown_equipped()
	var bag: Variant = data.get("scroll_bag", null)
	if bag is Dictionary:
		scroll_bag.clear()
		for key in (bag as Dictionary).keys():
			var id := str(key)
			if books.has(id) and is_scroll(id):
				scroll_bag[id] = int((bag as Dictionary)[key])
	# 装着的卷轴要是背包里已经没了（老存档 / 上次放光了），把格子也清掉
	_prune_equipped_scrolls()
	weapon_scrolls.resize(WEAPON_SLOTS)
	weapon_scrolls.fill("")
	var staff: Variant = data.get("weapon_scrolls", null)
	if staff is Array:
		var arr: Array = staff
		for i in mini(arr.size(), WEAPON_SLOTS):
			var sid := str(arr[i])
			if is_blessed(sid) and books.has(sid):
				weapon_scrolls[i] = sid
	active_slot = clampi(int(data.get("active_slot", 0)), 0, MAX_EQUIP - 1)
	var persistent: Variant = data.get("scroll_bonus", null)
	if persistent is Dictionary:
		scroll_bonus = (persistent as Dictionary).duplicate()
	changed.emit()


func power_of(id: String) -> float:
	var b: Dictionary = books[id]
	return float(b["power"]) * (1.0 + POWER_PER_STAR * star_of(id))


func side_of(id: String) -> float:
	var b: Dictionary = books[id]
	return float(b["side_amount"]) * maxf(0.0, 1.0 - SIDE_REDUCE_PER_STAR * star_of(id))


func upgrade(id: String) -> bool:
	if star_of(id) >= MAX_STAR:
		return false
	stars[id] = star_of(id) + 1
	changed.emit()
	return true


func equip(slot: int, id: String) -> void:
	if slot < 0 or slot >= MAX_EQUIP:
		return
	# 已经被删掉的书不能再装进来 —— 老存档里可能还留着它的 id。
	if not books.has(id):
		return
	# 装备栏能放：魔法书，和**普通**卷轴（放进来是为了按 K 手动放）。
	# 祝福卷轴不占装备栏 —— 它绑在法器上，走「武器附魔」。
	if is_blessed(id):
		return
	# 同一本书不能占两格
	for i in equipped.size():
		if equipped[i] == id:
			equipped[i] = ""
	equipped[slot] = id
	changed.emit()


## 把一张普通卷轴塞进第一个空装备格。放不下（或不是普通卷轴）返回 false。
## 把某一格清空（UI 用）。别让界面直接写 equipped —— 那样绕过 equip() 的校验。
func unequip(slot: int) -> void:
	if slot < 0 or slot >= equipped.size():
		return
	if equipped[slot] == "":
		return
	equipped[slot] = ""
	changed.emit()


func equip_scroll(id: String) -> bool:
	if not is_plain_scroll(id) or not books.has(id):
		return false
	if id in equipped:
		return true                     # 已经装着了，别占两个格子
	var slot := equipped.find("")
	if slot < 0:
		return false
	equip(slot, id)
	return true


## 背包里没有的卷轴，别继续占着装备格。
func _prune_equipped_scrolls() -> int:
	var cleared := 0
	for i in equipped.size():
		var id := equipped[i]
		if id != "" and is_scroll(id) and scroll_count(id) <= 0:
			equipped[i] = ""
			cleared += 1
	if cleared > 0:
		changed.emit()
	return cleared


## 把已经不存在的书从装备栏里踢掉。删书之后读老存档要靠它。
func discard_unknown_equipped() -> int:
	var cleared := 0
	for i in equipped.size():
		if equipped[i] != "" and not books.has(equipped[i]):
			equipped[i] = ""
			cleared += 1
	if cleared > 0:
		changed.emit()
	return cleared


func is_equipped(id: String) -> bool:
	return id in equipped


# ── 出战的那一本（右下角转盘转的就是它）───────────────────────────────


## 当前出战的书。转盘上摊开的那本。
func active_id() -> String:
	if active_slot < 0 or active_slot >= equipped.size():
		return ""
	return equipped[active_slot]


## 往前 / 往后转一格。空格子会跳过；一本都没装就转不动。
func rotate_active(step: int = 1) -> bool:
	if equipped.is_empty():
		return false
	var n := equipped.size()
	for _i in n:
		active_slot = posmod(active_slot + step, n)
		if equipped[active_slot] != "":
			changed.emit()
			rotated.emit()
			return true
	return false


## E 键：放出战魔法书的法术。
func cast_active() -> bool:
	if not HeroStats.can_attack():
		return false
	# 森林新版：魔法书暂不绑键（含以森林身份进圣殿）。
	if not HeroStats.active() and (Dimensions.current_id == Dimensions.DEFAULT_ID \
			or (TempleProgress.in_temple and TempleProgress.source_dimension == "forest")):
		return false
	var id := active_id()
	if id == "" or not books.has(id):
		return false
	# 出战格装的是普通卷轴的话，E 不放它 —— 卷轴只认 K（见 release_active_scroll）。
	if is_scroll(id):
		return false
	return trigger(id)


## 普通攻击时调这个：把杖上附的**主动型**祝福卷轴一起放出去。
##
## 附魔在法器上的祝福卷轴不占键位，它是"焊"在杖上的：
##   * 被动型（加属性）→ 插着就一直生效，见 bonus()
##   * 主动型（放法术）→ 跟着**普通攻击**放，用各自的冷却；**不会消耗**
##     （森林里玩家自己的普攻走 player_spell_caster，那里每次出手都会喊这一声）
func cast_weapon_scrolls() -> bool:
	var fired := false
	for sid in weapon_scrolls:
		if sid == "" or not books.has(sid):
			continue
		if books[sid]["arch"] == Arch.STAT_BUFF:
			continue
		if trigger(sid):
			fired = true
	return fired


## 插在法杖上的被动卷轴，一直生效。
func _staff_bonus(kind: String) -> float:
	var total := 0.0
	for sid in weapon_scrolls:
		if sid == "" or not BUFFS.has(sid):
			continue
		var row: Array = BUFFS[sid]
		if row[0] == kind:
			total += float(row[1])
	return total


# ── 卷轴：撕开用一次就没了 ─────────────────────────────────────────────


## 从背包里撕开一张。不看冷却，撕开就放，用完这张就没了。
func use_scroll(id: String) -> bool:
	if not is_scroll(id) or not books.has(id) or scroll_count(id) <= 0:
		return false
	# 需要目标的流派：场上没敌人就别烧（K 键那条路径一直有这层防护，
	# 背包直接点的那条以前没有 → 清完怪的间隙白烧一张，审查 M1）。
	if books[id]["arch"] == Arch.PROJECTILE and _nearest_enemy() == null:
		return false
	_take_scroll(id)
	_apply_scroll(id)
	changed.emit()
	return true


## K 键：把**当前出战格**里那张普通卷轴放掉。一次性，放完这张就没了。
##
##   * 只认普通卷轴 —— 祝福卷轴绑在法器上，是跟着普通攻击走的
##   * 没打中任何东西就不放（别把一张卷轴烧在空气里）
##   * 放光了顺手把这一格腾出来，转盘上就不会留个空图标
func release_active_scroll() -> bool:
	if not HeroStats.can_attack():
		return false
	var id := active_id()
	if id == "" or not is_plain_scroll(id):
		return false
	if scroll_count(id) <= 0:
		return false
	# 需要目标的流派：场上没敌人就先别烧卷轴
	if books[id]["arch"] == Arch.PROJECTILE and _nearest_enemy() == null:
		return false
	if not use_scroll(id):
		return false
	_prune_equipped_scrolls()
	return true


## 把祝福卷轴插进法杖。**普通卷轴插不上。**
##
## 插上去会把它从背包里拿走（转到杖上），**插着就一直插着** ——
## 用法杖放它不消耗，要拿下来才会回到背包。
## slot 传 -1 表示自动找第一个空槽。
func attach_scroll(id: String, slot: int = -1) -> bool:
	if not is_blessed(id) or scroll_count(id) <= 0:
		return false
	if slot < 0:
		slot = weapon_scrolls.find("")
	if slot < 0 or slot >= WEAPON_SLOTS:
		return false
	# 已经插在别的槽上就先拔下来
	detach_scroll(weapon_scrolls.find(id))
	_take_scroll(id)
	weapon_scrolls[slot] = id
	changed.emit()
	return true


## 拔下来，回背包。
func detach_scroll(slot: int) -> bool:
	if slot < 0 or slot >= weapon_scrolls.size() or weapon_scrolls[slot] == "":
		return false
	var id := weapon_scrolls[slot]
	weapon_scrolls[slot] = ""
	scroll_bag[id] = scroll_count(id) + 1
	changed.emit()
	return true


func _take_scroll(id: String) -> void:
	var left := scroll_count(id) - 1
	if left > 0:
		scroll_bag[id] = left
	else:
		scroll_bag.erase(id)


## 卷轴的"放一次"。被动类是永久加成，其余走和魔法书一样的施法。
func _apply_scroll(id: String) -> void:
	var b: Dictionary = books[id]
	if b["arch"] == Arch.STAT_BUFF:
		var kind := str(BUFFS[id][0]) if BUFFS.has(id) else ""
		if kind != "":
			scroll_bonus[kind] = float(scroll_bonus.get(kind, 0.0)) + float(BUFFS[id][1])
			return
	_cast(id)


## 被动类（STAT_BUFF / ON_KILL / MULTI_MOD）只装备就生效，不占触发。
func is_passive(id: String) -> bool:
	var b: Variant = books.get(id)
	if b == null:
		return false
	return b["arch"] in [Arch.STAT_BUFF, Arch.ON_KILL, Arch.MULTI_MOD]


## 手动触发（转盘点中的那本）。
func trigger(id: String) -> bool:
	if not books.has(id):
		return false
	var b: Dictionary = books[id]
	if cooldowns.get(id, 0.0) > 0.0:
		return false
	_cast(id)
	cooldowns[id] = float(b["cooldown"])
	if b["arch"] in [Arch.AURA, Arch.SLOW_FIELD]:
		active[id] = FIELD_DURATION
	return true


# ── 内部 ───────────────────────────────────────────────────────────────

func _cast(id: String) -> void:
	# 小镇等没有玩家的场景：直接把冷却回滚，别空引用崩（审查 M7）。
	if _player == null or not is_instance_valid(_player):
		cooldowns.erase(id)
		return
	var b: Dictionary = books[id]
	cooldowns[id] = float(b["cooldown"])
	var element: int = b["element"]
	var dmg := power_of(id) * PlayerEffects.zone_damage
	var attack_dmg := dmg * PlayerEffects.temple_damage_scale()

	# 副作用：驱动自己的生存数值。星级越高越轻。
	var side := side_of(id)
	if side > 0.0 and b["side_stat"] != "":
		Survival.push(b["side_stat"], side)

	match b["arch"]:
		Arch.PROJECTILE:
			_fire_projectiles(element, attack_dmg, int(b.get("count", 1)))
		Arch.NOVA:
			_area_damage(4.5, attack_dmg, element, 3.0)
			SkillRing.spawn(_player.global_position, 4.5, Elements.tint(element))
		Arch.GLOBAL_BURST:
			_area_damage(999.0, attack_dmg, element, 2.0)
			# 圈半径给真实的，不然 pixel_size 是 0，什么都看不到
			SkillRing.spawn(_player.global_position, 11.0, Elements.tint(element))
		Arch.SHIELD:
			# 暂时用"立刻回一截血"表示护盾，等有了伤害吸收再换
			GameState.heal_player(dmg * 0.5)
			SkillRing.spawn(_player.global_position, 3.0, Elements.tint(element))


## 随机沉默一张已装备的法术 duration 秒（护法·树木 / 护法·灵魂用）。
func silence_random(duration: float) -> bool:
	var pool: Array[String] = []
	for id in equipped:
		if id != "" and not silenced.has(id):
			pool.append(id)
	if pool.is_empty():
		return false
	silenced[pool[randi() % pool.size()]] = duration
	changed.emit()
	return true


func clear_silence() -> void:
	silenced.clear()
	changed.emit()


func silenced_count() -> int:
	return silenced.size()


func _tick_silence(delta: float) -> void:
	for id in silenced.keys():
		silenced[id] = float(silenced[id]) - delta
		if float(silenced[id]) <= 0.0:
			silenced.erase(id)


## 光环类法术的圈：以前每帧都 spawn 一个 SkillRing，割草时一分钟堆几百个节点；
## 现在每个光环 0.9 秒最多画一次圈（看起来像呼吸）。
var _aura_ring_cd: Dictionary = {}


func _tick_fields(delta: float) -> void:
	_tick_silence(delta)
	for id in equipped:
		if id == "" or not books.has(id):
			continue
		if float(active.get(id, 0.0)) <= 0.0:      # 没触发过就不生效
			continue
		var b: Dictionary = books[id]
		match b["arch"]:
			Arch.AURA:
				var r := float(b.get("radius", 3.5))
				var aura_dmg := power_of(id) * PlayerEffects.zone_damage \
						* PlayerEffects.temple_damage_scale() * delta
				_area_damage(r, aura_dmg, b["element"], 0.0)
				_aura_ring_cd[id] = maxf(0.0, float(_aura_ring_cd.get(id, 0.0)) - delta)
				if float(_aura_ring_cd.get(id, 0.0)) <= 0.0:
					_aura_ring_cd[id] = 1.6
					SkillRing.spawn(_player.global_position, r, Elements.tint(b["element"]))
			Arch.SLOW_FIELD:
				_slow_around(float(b.get("radius", 4.0)), 0.45)


func _fire_projectiles(element: int, dmg: float, count: int) -> void:
	# 和主法术一样：没有目标就不放，别把蓝耗在空气上
	var target := _nearest_enemy()
	if target == null:
		return
	var dir := (target.global_position - _player.global_position)
	if PlayerEffects.swimming:
		dir.z = 0.0
	else:
		dir.y = 0.0
	if dir.length() < 0.01:
		return
	dir = dir.normalized()
	var scene: PackedScene = load("res://scenes/spells/magic_bolt.tscn")
	if scene == null:
		return
	var parent := get_tree().get_first_node_in_group("projectile_container")
	if parent == null:
		parent = get_tree().current_scene
	for i in maxi(1, count):
		var spread := 0.0
		if count > 1:
			spread = deg_to_rad(14.0) * (float(i) / float(count - 1) - 0.5)
		var p := scene.instantiate()
		parent.add_child(p)
		if p is Node3D:
			(p as Node3D).global_position = _player.global_position + Vector3.UP * 0.9
		if p.has_method("set_element"):
			p.set_element(element)
		if p.has_method("launch"):
			var fan_axis := Vector3.BACK if PlayerEffects.swimming else Vector3.UP
			p.launch(dir.rotated(fan_axis, spread), dmg, 1.6, 18.0)


func _area_damage(radius: float, dmg: float, element: int, knockback: float) -> void:
	if dmg <= 0.0:
		return
	for node in get_tree().get_nodes_in_group("enemy"):
		var e := node as Node3D
		if e == null or not e.has_method("take_damage"):
			continue
		var off := e.global_position - _player.global_position
		if PlayerEffects.swimming:
			off.z = 0.0
		else:
			off.y = 0.0
		if off.length() > radius:
			continue
		var kind: Variant = e.get("element")
		var defender: int = kind if kind != null else -1
		var mult := Elements.effectiveness(element, defender)
		var push := off.normalized() if off.length() > 0.001 else Vector3.ZERO
		var hit_color: Variant = Elements.effectiveness_color(element, defender)
		if e.has_method("take_hit"):
			# 范围法术同样走 EnemyBase 胸口锚点：受击粒子 + 缩小后的属性 HitFx。
			e.call("take_hit", dmg * mult, push, knockback, hit_color,
					HitBurst.STYLE_RANGED, element)
		else:
			e.take_damage(dmg * mult, push, knockback, hit_color)
			HitFx.spawn(e.get_parent(), e.global_position, element)


## 领域减速：每帧刷新一次**限时**减速，领域结束就自然恢复。
## 以前直接乘 `move_speed`，领域结算几次就把速度永久压在 0.8（审查 S3）。
const SLOW_FIELD_HOLD := 0.35


func _slow_around(radius: float, factor: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	for node in get_tree().get_nodes_in_group("enemy"):
		var e := node as Node3D
		if e == null:
			continue
		if e.has_method("is_dead") and e.is_dead():
			continue
		if e.global_position.distance_to(_player.global_position) > radius:
			continue
		if e.has_method("apply_slow"):
			e.apply_slow(factor, SLOW_FIELD_HOLD)


func _nearest_enemy() -> Node3D:
	var best: Node3D = null
	var best_d := 14.0
	for node in get_tree().get_nodes_in_group("enemy"):
		var e := node as Node3D
		if e == null:
			continue
		var d := _player.global_position.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


## 36 本书的表。加新书就加一行。
func _build() -> void:
	var E := Elements.Kind
	var A := Arch
	var T := [
		# id, 名字, 等级, 属性, 流派, 威力, 冷却, 副作用的数值, 副作用量
		["meteor", "陨星坠落", 1, E.FIRE, A.GLOBAL_BURST, 55.0, 15.0, Survival.TEMPERATURE, 26.0],
		["absolute_zero", "绝对零度", 1, E.ICE, A.GLOBAL_BURST, 40.0, 16.0, Survival.HUMIDITY, -30.0],
		["abyss_gaze", "深渊凝视", 1, E.DARK, A.GLOBAL_BURST, 45.0, 15.0, Survival.SANITY, -26.0],
		["primal_storm", "元素风暴", 1, E.ARCANE, A.GLOBAL_BURST, 70.0, 18.0, "", 0.0],
		["mana_overload", "魔力过载", 1, E.ARCANE, A.STAT_BUFF, 0.0, 0.0, Survival.TEMPERATURE, 18.0],
		["sanctuary", "不朽庇护", 1, E.ARCANE, A.SHIELD, 90.0, 20.0, "", 0.0],
		["flame_nova", "火焰新星", 2, E.FIRE, A.NOVA, 34.0, 5.0, Survival.TEMPERATURE, 6.0],
		["frost_spike", "冰霜尖刺", 2, E.ICE, A.NOVA, 28.0, 5.5, Survival.HUMIDITY, -7.0],
		["chain_lightning", "连锁闪电", 2, E.WIND, A.PROJECTILE, 26.0, 4.0, "", 0.0],
		["wind_boomerang", "风刃回旋", 2, E.WIND, A.PROJECTILE, 30.0, 4.5, "", 0.0],
		["poison_cloud", "毒雾", 2, E.WATER, A.AURA, 14.0, 0.0, Survival.HUMIDITY, 5.0],
		["flame_cloak", "烈焰披风", 2, E.FIRE, A.AURA, 16.0, 0.0, Survival.TEMPERATURE, 8.0],
		["static_field", "静电力场", 2, E.WIND, A.AURA, 13.0, 0.0, "", 0.0],
		["stone_shield", "岩石护盾", 2, E.WATER, A.SHIELD, 55.0, 12.0, "", 0.0],
		["frost_armor", "寒冰护甲", 2, E.ICE, A.SHIELD, 45.0, 12.0, Survival.HUMIDITY, -6.0],
		["spark", "火花", 3, E.FIRE, A.PROJECTILE, 12.0, 1.6, Survival.TEMPERATURE, 2.0],
		["ice_shard", "冰锥", 3, E.ICE, A.PROJECTILE, 11.0, 1.6, Survival.HUMIDITY, -2.5],
		["gale_blade", "疾风刃", 3, E.WIND, A.PROJECTILE, 9.0, 1.1, "", 0.0],
		["tide_pulse", "潮涌", 3, E.WATER, A.NOVA, 12.0, 3.0, Survival.HUMIDITY, 3.0],
		["minor_shield", "魔法护盾", 3, E.ARCANE, A.SHIELD, 28.0, 9.0, "", 0.0],
		["haste", "疾行", 3, E.WIND, A.STAT_BUFF, 0.0, 0.0, "", 0.0],
		["greed", "贪婪", 3, E.ARCANE, A.STAT_BUFF, 0.0, 0.0, "", 0.0],
		["calm", "静心", 3, E.ARCANE, A.STAT_BUFF, 0.0, 0.0, "", 0.0],
		["insulation", "保温", 3, E.FIRE, A.STAT_BUFF, 0.0, 0.0, "", 0.0],
		["dry_ward", "除湿", 3, E.WIND, A.STAT_BUFF, 0.0, 0.0, "", 0.0],
		["vitality", "生命力", 3, E.WATER, A.STAT_BUFF, 0.0, 0.0, "", 0.0],
		["focus", "专注", 3, E.ARCANE, A.STAT_BUFF, 0.0, 0.0, "", 0.0],
	]
	for row in T:
		books[row[0]] = {
			"id": row[0], "name": row[1], "tier": row[2], "element": row[3],
			"arch": row[4], "power": row[5], "cooldown": row[6],
			"side_stat": row[7], "side_amount": row[8],
		}
