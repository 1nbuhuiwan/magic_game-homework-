class_name PlayerEffects
extends RefCounted
## 生存数值 → 玩法后果的**唯一**映射处。
##
## "出界了会怎样"全部写在这一个文件里，方便一眼看全貌、也方便调平衡。
## 消费方（玩家、施法、敌人）只调用这里的函数，不自己写公式。
##
## 设计原则：每个方向的惩罚都罚在不同的事情上。
## 如果都只是掉血，那就等于做了三条血条，玩家只会觉得烦。

## ── 关卡的区域倍率 ─────────────────────────────────────
## 目前只有海洋关卡会改：按玩家所在赛道设置（海面攻击低、水里攻击高、深海移速慢）。
## 其它关卡恒为 1.0；海洋关卡退出时会复位。
static var zone_damage: float = 1.0
static var zone_move: float = 1.0
## 游泳模式（海洋侧视关卡）：重力关掉，角色在 X（水平）/ Y（上下深度）平面里游。
## 海面就是上面，深海就是下面；其它关卡为 false。
static var swimming: bool = false


static func set_zone(damage_mult: float, move_mult: float) -> void:
	zone_damage = damage_mult
	zone_move = move_mult


static func set_swimming(on: bool) -> void:
	swimming = on


## ── 温度 ───────────────────────────────────────────────
## 失温：手脚僵硬，移速和攻速一起降。
const CHILL_MOVE_PENALTY := 0.40
const CHILL_ATTACK_PENALTY := 0.35
## 过热：法力蒸发，冷却最多拉到 2 倍（掉血和抽湿写在 survival.gd 里）。
const HEAT_COOLDOWN_PENALTY := 1.0
## 过热时，冰属性伤害减半 —— 冰是过热的解药。
const OVERHEAT_ICE_DAMAGE_REDUCTION := 0.5
## 过热时挨一记冰，额外把温度压下去多少（除了正常的湿度效果之外）。
const OVERHEAT_ICE_COOLING := 6.0

## ── 湿度 ───────────────────────────────────────────────
## 过湿：法术打滑，散射最多扩大 1.5 倍。
const WET_SPREAD_PENALTY := 1.5
## 过干：易燃，受火属性的推动量最多放大 80%。
const DRY_HEAT_VULNERABILITY := 0.8

## ── 精神 ───────────────────────────────────────────────
## 崩溃（限时 10 秒）：攻速和伤害都大幅提升，代价是之后昏迷。
const COLLAPSE_ATTACK_BONUS := 0.5
const COLLAPSE_DAMAGE_BONUS := 0.6
## 亢奋（限时 10 秒）：攻速加快，但持续掉血，之后进入疲劳。
const FRENZY_ATTACK_BONUS := 0.4
## 疲劳（后遗症）：移速和攻速一起降。
const FATIGUE_MOVE_PENALTY := 0.3
const FATIGUE_ATTACK_PENALTY := 0.4

## ── 湿度 × 温度的联动 ──────────────────────────────────
## 湿度大 + 温度低 → 空气里水分子多，结冰效率高 → 冰属性攻速提升。
## 两头都要占才有加成（相乘），所以这是"又湿又冷"的专属收益。
const ICE_AFFINITY_MAX_BONUS := 0.6


static func move_speed_scale() -> float:
	var scale := 1.0
	scale -= CHILL_MOVE_PENALTY * severity(Survival.TEMPERATURE, false)
	if Statuses.is_aftermath(Statuses.FRENZY):
		scale -= FATIGUE_MOVE_PENALTY
	# 主角专属：骷髅人骨折 / 骨龄过高都会变慢
	return maxf(0.0, scale * HeroStats.move_scale() * zone_move)


static func attack_speed_scale(element: int = -1) -> float:
	var scale := 1.0
	scale -= CHILL_ATTACK_PENALTY * severity(Survival.TEMPERATURE, false)
	if Statuses.is_active(Statuses.COLLAPSE):
		scale += COLLAPSE_ATTACK_BONUS
	if Statuses.is_active(Statuses.FRENZY):
		scale += FRENZY_ATTACK_BONUS
	if Statuses.is_aftermath(Statuses.FRENZY):
		scale -= FATIGUE_ATTACK_PENALTY
	if element == Elements.Kind.ICE:
		scale += ICE_AFFINITY_MAX_BONUS * ice_affinity()
	if TempleProgress.in_temple:
		scale *= 1.0 + TempleProgress.attack_speed_bonus()
	# 主角专属：骨折之后挥不动
	return maxf(0.05, scale * HeroStats.attack_scale())


## 冰系亲和度 0~1：偏湿程度 × 偏冷程度。
static func ice_affinity() -> float:
	return lean_up(Survival.HUMIDITY) * lean_down(Survival.TEMPERATURE)


## 这条数值比中性高多少（0~1）。
static func lean_up(stat_id: String) -> float:
	var stat := Survival.get_stat(stat_id)
	if stat == null:
		return 0.0
	return clampf((stat.value - stat.neutral) / maxf(stat.neutral, 0.001), 0.0, 1.0)


## 这条数值比中性低多少（0~1）。
static func lean_down(stat_id: String) -> float:
	var stat := Survival.get_stat(stat_id)
	if stat == null:
		return 0.0
	return clampf((stat.neutral - stat.value) / maxf(stat.neutral, 0.001), 0.0, 1.0)


static func cast_cooldown_scale() -> float:
	# 森林：过热把冷却拉长；海洋：水温过高同理（见 HeroStats.cast_cooldown_scale）
	return (1.0 + HEAT_COOLDOWN_PENALTY * severity(Survival.TEMPERATURE, true)) \
			* HeroStats.cast_cooldown_scale()


static func spread_scale() -> float:
	return 1.0 + WET_SPREAD_PENALTY * severity(Survival.HUMIDITY, true)


## 圣殿内专属伤害倍率（维度能力 + 通关维度加成）；圣殿外恒为 1.0。
## 已走 damage_scale() 的伤害不要重复乘，绕过它的直接伤害用它补一次。
static func temple_damage_scale() -> float:
	if not TempleProgress.in_temple:
		return 1.0
	return 1.0 + TempleProgress.damage_bonus()


## 法术伤害倍率。目前只有崩溃会放大输出。
static func damage_scale() -> float:
	var scale := 1.0
	if Statuses.is_active(Statuses.COLLAPSE):
		scale *= 1.0 + COLLAPSE_DAMAGE_BONUS
	if Skills.is_active(Skills.WARRIOR):
		scale *= 1.0 + Skills.WARRIOR_DAMAGE_BONUS
	scale *= temple_damage_scale()
	return scale * zone_damage


## 挨打时的伤害倍率。element 传 -1 表示无属性攻击。
static func damage_taken_scale(element: int = -1) -> float:
	var scale := 1.0
	if element >= 0:
		# 属性相克：敌人的属性克你的主属性时，打你更疼。
		scale *= Elements.effectiveness(element, Mage.primary_element())
	if element == Elements.Kind.ICE and severity(Survival.TEMPERATURE, true) > 0.0:
		scale *= 1.0 - OVERHEAT_ICE_DAMAGE_REDUCTION
	# 主角专属：骨密度当护甲用（每次挨打只调一次，骨折判定在那边）
	if TempleProgress.in_temple:
		scale *= TempleProgress.damage_taken_scale()
	return scale * HeroStats.damage_taken_scale()


## 昏迷：不能走，也不能施法。
static func is_stunned() -> bool:
	return Statuses.is_stunned()


## 挨某种属性打时的总倍率 = 法师抗性 × 过干易燃。
static func element_scale(element: int) -> float:
	var scale := Mage.resistance_for(element)
	scale *= Elements.effectiveness(element, Mage.primary_element())
	if element == Elements.Kind.FIRE:
		scale *= 1.0 + DRY_HEAT_VULNERABILITY * severity(Survival.HUMIDITY, false)
	return scale


## 敌人打中玩家时统一走这里，别在敌人脚本里自己算。
static func apply_element_hit(element: int, base_amount: float) -> void:
	# 维度主角自己的数值也在这条链路上被推（海洋：水温）。
	HeroStats.apply_element_hit(element, base_amount)
	var stat_id := Elements.target_stat(element)
	if stat_id == "":
		return
	var direction := Elements.push_direction(element)
	if is_zero_approx(direction):
		return
	Survival.push(stat_id, direction * base_amount * element_scale(element))

	# 过热时挨冰打会降温。冰对过热的火法师来说是解药，不是威胁。
	if element == Elements.Kind.ICE and severity(Survival.TEMPERATURE, true) > 0.0:
		Survival.push(Survival.TEMPERATURE, -OVERHEAT_ICE_COOLING)


static func severity(stat_id: String, over: bool) -> float:
	var stat := Survival.get_stat(stat_id)
	if stat == null:
		return 0.0
	return stat.over_severity() if over else stat.under_severity()
