extends Node
## 维度主角的**专属数值**。
##
## 森林那套是温度/湿度/精神（`Survival`），人人都有；
## 这里装的是"只有这个维度的主角才有"的东西。
##
## 一个数值只是 0~100 的一个数，**它怎么影响玩法全在下面这个文件里**：
##   `_tick_xxx()`   每秒怎么变
##   `damage_taken_scale()` / `move_scale()` / `attack_scale()` / `can_attack()`
##                   几个钩子，被 PlayerEffects、施法、玩家分别读走
## 加一位主角 = 往 HERO_STATS 加一段 + 写一个 `_tick_xxx()`。

signal changed()

## 每位主角的数值表。森林没有（它走选人流程，主角是玩家自己挑的法师）。
const HERO_STATS := {
	"skeleton": [
		{"id": "bone_density", "label": "骨密度", "color": Color(0.88, 0.85, 0.72),
			"start": 50.0},
		{"id": "bone_age", "label": "骨龄", "color": Color(0.74, 0.66, 0.48),
			"start": 20.0},
		{"id": "rebirth", "label": "重生", "color": Color(0.82, 0.44, 0.44),
			"start": 0.0},
	],
	"shark": [
		{"id": "oxygen", "label": "含氧量", "color": Color(0.62, 0.88, 0.98),
			"start": 50.0, "band": 15.0},
		{"id": "water_temp", "label": "水温", "color": Color(0.96, 0.66, 0.42),
			"start": 50.0, "band": 15.0},
		{"id": "ph", "label": "酸碱度", "color": Color(0.72, 0.92, 0.52),
			"start": 50.0, "band": 15.0},
	],
	"mud": [
		{"id": "mud", "label": "泥量", "color": Color(0.72, 0.58, 0.36),
			"start": 50.0},
		{"id": "wet", "label": "湿度", "color": Color(0.52, 0.74, 0.86),
			"start": 50.0, "band": 15.0},
		{"id": "humus", "label": "养分", "color": Color(0.58, 0.78, 0.42),
			"start": 0.0},
	],
}

## ── 骷髅人 ────────────────────────────────────────────────────────────
## 骨密度：相当于护甲等级。**适中最好** —— 太低不抗打，太高虽然减伤更多，
## 但挨打时有概率骨折（移速+攻速一起降），骨折本身也会把密度打回去。
const BONE_MID := 50.0
const BONE_REDUCTION_MID := 0.40        ## 密度 50 时的减伤
const BONE_REDUCTION_MAX := 0.60        ## 密度 100 时的减伤
const BONE_FRACTURE_CHANCE_MAX := 0.30  ## 密度 100 时挨打的骨折概率
const FRACTURE_TIME := 6.0
const FRACTURE_MOVE_PENALTY := 0.35
const FRACTURE_ATTACK_PENALTY := 0.35
const FRACTURE_DENSITY_LOSS := 15.0
## 骨龄低时密度自己往硬里长；骨龄超标后反过来掉。
const BONE_REGEN := 1.6
const BONE_DECAY := 4.0

## 骨龄：开局 20，一直涨；**击杀怪物算补进新骨，把它压回去**。
const BONE_AGE_START := 20.0
const BONE_AGE_THRESHOLD := 60.0
const BONE_AGE_RATE := 1.0              ## 每秒自然增长
const BONE_AGE_PER_KILL := -2.0         ## 每"近战"杀一只补的新骨
const AGE_MOVE_PENALTY_MAX := 0.25      ## 骨龄 100 时移速最多降这么多

## 两套攻击：远程丢骨刺**吃老本**（骨密度掉），贴身用骨刀斩杀**才换得到新骨**。
## 所以想维持骨密度就得往怪堆里钻 —— 这是骷髅人的核心取舍。
const RANGED_DENSITY_COST := 1.2        ## 每放一次骨刺掉多少骨密度
const MELEE_BONE_GAIN := 6.0            ## 骨刀斩杀换回多少骨密度

## 重生进度：肉体在骨头上反复"重生→衰老→腐败"。
## 长满 = 变回凡人，**不能攻击**，只能等它自己腐败回去。
## 战斗里靠 Q 的腐坏魔法手动压住它。
const REBIRTH_RATE := 3.0               ## 每秒长肉
const REBIRTH_DECAY_RATE := 12.0        ## 变凡后每秒腐败回去
const DECAY_SUPPRESS := 22.0            ## 腐坏魔法一次压掉多少
const DECAY_COOLDOWN := 5.0
const DECAY_MANA := 6.0
## 腐坏魔法顺手腐化周围的敌人。**伤害很低** —— 它是控制手段，不是输出手段。
const DECAY_DAMAGE := 5.0
const DECAY_RADIUS := 4.0

## ── 鲨鱼娘（海洋） ─────────────────────────
## 三条数值：含氧量 / 水温 / 酸碱度。
## 玩法核心：**必须一直游**（停下来就缺氧），水温是含氧量的反向阀门，
## 酸碱度被喷酸怪（往酸侧推）和自己的 Q（往碱侧推）两头拉扯。
const OXY_DECAY := 2.6              ## 站着不动每秒掉多少含氧量
const OXY_GAIN := 4.0               ## 全速游动每秒回多少
const OXY_MOVE_MIN := 0.35          ## 速度低于这个比例就算"没在游"
const OXY_COLD_GAIN := 0.7          ## 水温过低时额外补氧（按严重度）
const OXY_HEAT_LOSS := 0.9          ## 水温过高时额外掉氧（按严重度）
const OXY_BUBBLE_DRAIN := 2.5       ## 气泡病（含氧过高）每秒掉血
const OXY_LOW_MOVE := 0.35          ## 缺氧时移速最多降多少
const OXY_LOW_ATTACK := 0.35        ## 缺氧时攻速最多降多少
const WATER_DRIFT := 1.2            ## 水温每秒朝中性回正多少
const WATER_HEAT_COOLDOWN := 1.0    ## 水温过高时施法冷却最多 ×2
const WATER_HEAT_DRAIN := 2.5       ## 水温过高每秒掉血（按严重度）
const WATER_COLD_MOVE := 0.35       ## 水温过低移速最多降多少
const WATER_COLD_ATTACK := 0.30     ## 水温过低攻速最多降多少
const WATER_PUSH_PER_IMPULSE := 0.55 ## 敌人每次命中推水温 = 这个 × 冲量
const PH_DRIFT := 1.0               ## 酸碱度每秒朝中性回正多少
const PH_DRAIN := 3.0               ## 过酸/过碱每秒掉血（按严重度）
const PH_ACID_PER_FLASK := 8.0      ## 中一发酸液往酸侧推多少
const OXY_Q_GAIN := 30.0            ## Q 增压加氧：瞬间回多少含氧量
const PH_Q_PUSH := 12.0             ## Q 把酸碱度往碱侧推多少（CO₂ 被过度驱散）
const OXY_Q_COOLDOWN := 6.0
const OXY_Q_MANA := 6.0
## 2026-12-23 新规则：游动（与冷水）的补氧**最多补到安全上限 65**，不会把自己游成气泡病；
## 越靠近海平面，含氧量被顶得越高（可以超过 65 → 才吃过高惩罚）；深海则不会含氧过高。
const OXY_SAFE_HIGH := 65.0         ## = 中性 50 + band 15（安全区上沿）
const OXY_SURFACE_TOP_Y := -0.4     ## 玩家能浮到的最上面（与 ocean_level.WATER_TOP_Y 一致）
const OXY_SURFACE_ZERO_Y := -10.0   ## 浅海/深海分界：到这里海面补氧降为 0，且算深海
const OXY_SURFACE_GAIN := 2.5       ## 贴着海平面时每秒额外补氧（按离海面的远近线性衰减）
const OXY_DEEP_RELIEF := 6.0        ## 深海把过量含氧（>65）压回 65 的速度

## ── 大招（O 键，2026-12-23；12-23 晚改成「指向性光波」；12-25 加临时版三位主角）──
## 有大招的主角：鲨鱼娘 / 骷髅人 / 泥人 / 火焰人 / 冰人。
## O 槽（原 E 魔法书键改到 O）在 HeroStats.has_ultimate() 时改放大招；冷却和蓝耗都在这里管。
## 光波型（UltWave）：朝最近的敌人（ULT_AIM_RANGE 内）放；没敌人就朝玩家当前朝向。
## 光波只扫过自己的那条带子（宽 ULT_WIDTH、射程 ULT_RANGE），沿路每个敌人各吃一次、
## 被沿波的方向击退；侧边/背后/射程外不受伤。
## 伤害一律吃属性相克与 PlayerEffects.damage_scale()。
##   鲨鱼娘「怒海狂涛」：水属性 150 伤害，射程 24m、宽 4m；含氧量补到至少 65、酸碱度拉回 50（施放即生效）。
##   骷髅人「骨刺风暴」：风属性 (105 + 骨密度×0.5) 伤害（50→130，100→155），射程 22m、宽 3.6m；
##                        光波首次命中敌人时骨密度 +8（上限 100）。
##   泥人「沼潮迸发」：自身半径 8m 水属性 110 范围攻击；命中至少一敌额外回泥 25（一次，封顶 100）。
##   火焰人「熔岩扇爆」：朝最近敌人 / 无敌人时当前朝向，前方 120°、半径 12m 火属性 180 带击退。
##   冰人「冰川裂锋」：冰属性 140 伤害光波，射程 26m、宽 5m、强击退 10。
const ULT_COOLDOWN := 20.0
const ULT_MANA := 15.0
const ULT_AIM_RANGE := 30.0         ## 自动索敌半径（找最近的敌人定光波方向；没有就朝朝向）
const SHARK_ULT_DAMAGE := 150.0
const SHARK_ULT_RANGE := 24.0
const SHARK_ULT_WIDTH := 4.0
const SHARK_ULT_KNOCKBACK := 8.0
const SHARK_ULT_OXY_FLOOR := 65.0   ## 含氧量补到至少 65（安全上限；已经更高就不动，深海不会因此过高）
const SHARK_ULT_PH_RESET := 50.0    ## 酸碱度拉回中性 50
const SKELETON_ULT_DAMAGE := 105.0
const SKELETON_ULT_BONE_SCALE := 0.5 ## 每点骨密度加多少大招伤害（50 → 130，100 → 155）
const SKELETON_ULT_RANGE := 22.0
const SKELETON_ULT_WIDTH := 3.6
const SKELETON_ULT_KNOCKBACK := 7.0
const SKELETON_ULT_BONE_GAIN := 8.0
const MUD_ULT_DAMAGE := 110.0
const MUD_ULT_RADIUS := 8.0
const MUD_ULT_KNOCKBACK := 2.0
const MUD_ULT_MUD_GAIN := 25.0      ## 命中至少一敌额外回泥一次（不溢出）
const MUD_ULT_TEX := "res://assets/sprites/fx/ult_mud.png"
const FLAME_ULT_DAMAGE := 180.0
const FLAME_ULT_RADIUS := 12.0
const FLAME_ULT_HALF_DEGREES := 60.0 ## 总张角 120°
const FLAME_ULT_KNOCKBACK := 7.0
const FLAME_ULT_TEX := "res://assets/sprites/fx/ult_flame.png"
const FROST_ULT_DAMAGE := 140.0
const FROST_ULT_RANGE := 26.0
const FROST_ULT_WIDTH := 5.0
const FROST_ULT_KNOCKBACK := 10.0

## ── 泥人（污地） ─────────────────────────────────────────────────────
## 三条数值：泥量 / 湿度 / 养分。
## 核心循环：**泥量是你可再生的第二条命** —— 挨打先扣泥、扣光才漏到血；
## 泥靠吞噬（击杀）补回来，站着不动会风干。湿度是外部阀门（水泡软、火烤干），
## 养分是「输出 ↔ 生存」的兑换券：攒着攻速快，但会把泥烤干，按 Q 花掉它换泥 + 泥沼控场。
const MUD_KILL_NEAR := 10.0         ## 近处（≤4m）击杀吞噬多少泥
const MUD_KILL_FAR := 4.0           ## 远处击杀只能舔到一点
const MUD_MELEE_RANGE := 4.0        ## 「近处击杀」的距离判定
const MUD_DRY := 1.2                ## 每秒自然风干
const MUD_DRY_AIR_SCALE := 1.8      ## 湿度偏低（干裂）时风干加速
const MUD_WET_AIR_SCALE := 0.4      ## 湿度偏高（稀泥）时风干减缓
const MUD_PER_DAMAGE := 1.5         ## 每挡 1 点伤害消耗多少泥
const MUD_ARMOR_MAX := 0.30         ## 满泥时的减伤
const MUD_HEAVY_MOVE_MAX := 0.28    ## 满泥时移速最多降多少（太沉）

const WET_DRIFT := 1.5              ## 湿度每秒回正
const WET_DRY_ATTACK := 0.30        ## 干裂时攻速最多降多少
const WET_DRY_MUD_LOSS := 2.5       ## 干裂时每秒额外碎掉多少泥（按严重度）
const WET_SLOPPY_ARMOR_SCALE := 0.5 ## 稀泥把减伤砍半
const WET_SLOPPY_MOVE := 0.20       ## 稀泥时移速最多降多少
const WET_PUSH_PER_IMPULSE := 0.7   ## 敌人每次命中推湿度 = 这个 × 冲量（水 + / 火 −）

const HUMUS_PER_KILL := 6.0         ## 每杀一只攒多少养分
const HUMUS_DECAY := 2.0            ## 养分每秒自然发酵消耗
const HUMUS_ATTACK_MAX := 0.40      ## 满养分时攻速最多 +多少
const HUMUS_HOT := 60.0             ## 超过这条线开始「发酵放热」，额外烤干泥
const HUMUS_DRY_RATE := 1.6         ## 发酵放热每秒额外掉多少泥（按超出比例）

const MUD_Q_GAIN := 25.0            ## Q 泥沼吞噬：直接回多少泥
const MUD_Q_PER_HIT := 3.0          ## Q 每吸到一个敌人额外回多少泥
const MUD_Q_DAMAGE := 8.0           ## Q 对范围内敌人的伤害
const MUD_Q_RADIUS := 4.0           ## Q 泥沼半径
const MUD_Q_SLOW := 0.45            ## Q 泥沼把敌人减速到原速的多少
const MUD_Q_SLOW_TIME := 2.5        ## 减速持续秒数
const MUD_Q_HUMUS_COST := 20.0      ## Q 需要多少养分
const MUD_Q_COOLDOWN := 6.0
const MUD_Q_MANA := 6.0

var hero_id: String = ""
## id -> 当前值
var stats: Dictionary = {}
## id -> 定义（label / color）
var defs: Dictionary = {}

var _fracture_left := 0.0
var _decay_cd := 0.0
var _mortal := false
## O 大招冷却（有大招的主角共用；与 Q 的 _decay_cd 各算各的；active=false 也照走）
var _ult_cd := 0.0


func _ready() -> void:
	# 击杀事件：泥人靠吞噬残骸补泥（近处补得多），其他主角自己忽略。
	EventBus.enemy_died.connect(_on_enemy_died)


## 进维度时调。传 "" 或森林那种没有专属数值的维度 = 整套关掉。
func setup(new_hero: String) -> void:
	hero_id = new_hero
	stats.clear()
	defs.clear()
	_fracture_left = 0.0
	_decay_cd = 0.0
	_mortal = false
	_ult_cd = 0.0
	for d in HERO_STATS.get(hero_id, []):
		var def: Dictionary = d.duplicate()
		defs[str(def["id"])] = def
		stats[str(def["id"])] = float(def["start"])
	changed.emit()


func active() -> bool:
	return not stats.is_empty()


func value(id: String) -> float:
	return float(stats.get(id, 0.0))


func add(id: String, delta: float) -> void:
	if not stats.has(id):
		return
	stats[id] = clampf(float(stats[id]) + delta, 0.0, 100.0)


## 挨打时先扣泥：每 MUD_PER_DAMAGE 点泥挡 1 点伤害，泥不够才漏到血。
## 返回真正该扣血的伤害量（0 = 全被泥挡下）。GameState.damage_player 调它。
func absorb_damage(amount: float) -> float:
	if hero_id != "mud" or amount <= 0.0:
		return amount
	var mud := value("mud")
	if mud <= 0.0:
		return amount
	var absorbed := minf(amount, mud / MUD_PER_DAMAGE)
	add("mud", -absorbed * MUD_PER_DAMAGE)
	changed.emit()
	return amount - absorbed


# ── 每秒 ───────────────────────────────────────────────────────────────


func _process(delta: float) -> void:
	# 火 / 冰没有专属数值（active=false）但 O 大招冷却必须继续走，所以先扣 _ult_cd。
	_ult_cd = maxf(0.0, _ult_cd - delta)
	if not active():
		return
	_fracture_left = maxf(0.0, _fracture_left - delta)
	_decay_cd = maxf(0.0, _decay_cd - delta)
	match hero_id:
		"skeleton":
			_tick_skeleton(delta)
		"shark":
			_tick_shark(delta)
		"mud":
			_tick_mud(delta)
	# 倒下等待结算 / 剧情昏迷时不能放 Q（和 skills.gd 的口径一致，审查 M8）
	var can_act := not GameState.dead and not GameState.unconscious
	if can_act and Input.is_action_just_pressed("hero_skill"):
		match hero_id:
			"skeleton":
				cast_decay()
			"shark":
				cast_oxygenate()
			"mud":
				cast_mud_feast()


func _tick_skeleton(delta: float) -> void:
	# 骨龄：一直在涨，只有**骨刀斩杀**能补新骨压回去（见 note_melee_kill）
	add("bone_age", BONE_AGE_RATE * delta)
	var aged := value("bone_age") >= BONE_AGE_THRESHOLD
	# 骨密度：骨龄没超标就慢慢变硬，超标了就开始变脆
	add("bone_density", (-BONE_DECAY if aged else BONE_REGEN) * delta)

	# 重生进度：长肉 → 满 → 变凡人 → 自己腐败回去 → 又变回骷髅
	if _mortal:
		add("rebirth", -REBIRTH_DECAY_RATE * delta)
		if value("rebirth") <= 0.01:
			_mortal = false
			changed.emit()
	else:
		add("rebirth", REBIRTH_RATE * delta)
		if value("rebirth") >= 100.0:
			_mortal = true
			changed.emit()

## 玩家在水里的位置：x = 海面补氧系数（0~1，离海平面越近越大），
## y = 1 表示在深海（y <= -10）。只在海洋游泳模式下按世界 y 算；陆上 / 圣殿为 (0, 0)。
func _sea_position() -> Vector2:
	if not PlayerEffects.swimming:
		return Vector2.ZERO
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return Vector2.ZERO
	var y := p.global_position.y
	var near_surface := clampf((y - OXY_SURFACE_ZERO_Y) / (OXY_SURFACE_TOP_Y - OXY_SURFACE_ZERO_Y),
			0.0, 1.0)
	return Vector2(near_surface, 1.0 if y <= OXY_SURFACE_ZERO_Y else 0.0)


## 气泡病（含氧过高）的严重度：深海不算 —— 那里多出来的氧会被压回 65。
func _high_oxygen_severity() -> float:
	if _sea_position().y > 0.5:
		return 0.0
	return _severity("oxygen", true)


func _tick_shark(delta: float) -> void:
	# 水温：每秒朝中性回正；敌人命中由 apply_element_hit() 推。
	_drift("water_temp", WATER_DRIFT * delta)
	# 含氧量：游得快就补、站着就掉；水冷补氧、水热掉氧。
	# 「游动 / 冷水」的正增量在 65（安全上限）封顶 —— 不会游着游着把自己游进气泡病；
	# 只有靠近海平面的额外补氧能把含氧量推过 65（越靠海面越快），这时才会吃过高惩罚。
	var sea := _sea_position()
	var speed_ratio := _player_speed_ratio()
	var oxy := lerpf(-OXY_DECAY, OXY_GAIN, clampf(speed_ratio / OXY_MOVE_MIN, 0.0, 1.0))
	oxy += OXY_COLD_GAIN * _severity("water_temp", false)
	oxy -= OXY_HEAT_LOSS * _severity("water_temp", true)
	if oxy > 0.0:
		var headroom := maxf(0.0, OXY_SAFE_HIGH - value("oxygen"))
		add("oxygen", minf(oxy * delta, headroom))
	else:
		add("oxygen", oxy * delta)
	# 海面补氧：按离海平面的远近（浅海越往上越多，深海为 0）线性给。
	if sea.x > 0.0:
		add("oxygen", OXY_SURFACE_GAIN * sea.x * delta)
	# 深海不会含氧过高：多出来的部分（> 65）往 65 收。
	if sea.y > 0.5:
		var excess := value("oxygen") - OXY_SAFE_HIGH
		if excess > 0.0:
			add("oxygen", -minf(OXY_DEEP_RELIEF * delta, excess))
	# 酸碱度：慢慢回正。
	_drift("ph", PH_DRIFT * delta)
	# 持续掉血：气泡病 + 水温过高 + 过酸/过碱，都按出界严重度插值。
	var drain := OXY_BUBBLE_DRAIN * _high_oxygen_severity() \
			+ WATER_HEAT_DRAIN * _severity("water_temp", true) \
			+ PH_DRAIN * (_severity("ph", true) + _severity("ph", false))
	if drain > 0.0:
		GameState.damage_player(drain * delta)


## 泥人：泥量风干 / 湿度回正 / 养分发酵。
func _tick_mud(delta: float) -> void:
	# 湿度：每秒朝中性回正；敌人命中由 apply_element_hit() 推。
	_drift("wet", WET_DRIFT * delta)
	# 泥量：自然风干；干裂加速、稀泥减缓；养分过热（发酵放热）额外烤干。
	var dry := MUD_DRY
	var arid := _severity("wet", false)
	var sloppy := _severity("wet", true)
	if arid > 0.0:
		dry *= lerpf(1.0, MUD_DRY_AIR_SCALE, arid)
	elif sloppy > 0.0:
		dry *= lerpf(1.0, MUD_WET_AIR_SCALE, sloppy)
	var hot := clampf((value("humus") - HUMUS_HOT) / maxf(100.0 - HUMUS_HOT, 0.001), 0.0, 1.0)
	dry += HUMUS_DRY_RATE * hot
	var loss := dry + WET_DRY_MUD_LOSS * arid
	if loss > 0.0:
		add("mud", -loss * delta)
	# 养分：每秒自然发酵消耗，所以不给它找点事做就会见底。
	add("humus", -HUMUS_DECAY * delta)


## 当前移动速度占"正常移速"的比例（0~1）。含氧量就看它。
func _player_speed_ratio() -> float:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player == null:
		return 0.0
	# 侧视海洋（游泳模式）的"游动"在 X/Y 平面里：上下潜也算在游
	var flat: Vector3
	if PlayerEffects.swimming:
		flat = Vector3(player.velocity.x, player.velocity.y, 0.0)
	else:
		flat = Vector3(player.velocity.x, 0.0, player.velocity.z)
	var top: float = player.move_speed * PlayerEffects.move_speed_scale()
	if top <= 0.01:
		return 0.0
	return clampf(flat.length() / top, 0.0, 1.0)


## 把一条数值每秒朝中性（50）推 delta。
func _drift(id: String, delta: float) -> void:
	var gap := 50.0 - value(id)
	if is_zero_approx(gap) or delta <= 0.0:
		return
	add(id, signf(gap) * minf(absf(gap), delta))


## 出界严重度（和 SurvivalStat 同一套算法）：0 = 刚好压线，1 = 顶到头。
func _severity(id: String, over: bool) -> float:
	if not stats.has(id):
		return 0.0
	var band := float(defs[id].get("band", 15.0))
	var v := value(id)
	if over:
		var upper := 50.0 + band
		return clampf((v - upper) / maxf(100.0 - upper, 0.001), 0.0, 1.0)
	var lower := 50.0 - band
	return clampf((lower - v) / maxf(lower, 0.001), 0.0, 1.0)


## 缺氧的扭曲强度（0~1），HUD 拿它做屏幕扭曲。
func dizzy_amount() -> float:
	if hero_id != "shark":
		return 0.0
	return _severity("oxygen", false)


## 敌人命中时推水温：火 ↑，冰/风/水 ↓（按冲量缩放）。
func apply_element_hit(kind: int, impulse: float) -> void:
	if impulse <= 0.0:
		return
	if hero_id == "shark":
		var direction := 0.0
		match kind:
			Elements.Kind.FIRE:
				direction = 1.0
			Elements.Kind.ICE:
				direction = -1.0
			Elements.Kind.WIND:
				direction = -0.7
			Elements.Kind.WATER:
				direction = -0.5
			_:
				return
		add("water_temp", direction * WATER_PUSH_PER_IMPULSE * impulse)
		changed.emit()
	elif hero_id == "mud":
		# 泥人的湿度：水把它泡软（↑），火把它烤干（↓），冰风偏干。
		var d := 0.0
		match kind:
			Elements.Kind.WATER:
				d = 1.0
			Elements.Kind.ICE:
				d = -0.6
			Elements.Kind.FIRE:
				d = -1.0
			Elements.Kind.WIND:
				d = -0.4
			_:
				return
		add("wet", d * WET_PUSH_PER_IMPULSE * impulse)
		changed.emit()


## 酸液命中：酸碱度往酸侧推（喷酸怪那种）。
func apply_acid_hit(amount: float) -> void:
	if hero_id != "shark" or amount <= 0.0:
		return
	add("ph", -amount)
	changed.emit()


## Q：增压加氧。瞬间把含氧量拉一截，副作用是 CO₂ 被过度驱散 → 往碱侧推。
func cast_oxygenate() -> bool:
	if hero_id != "shark" or _decay_cd > 0.0:
		return false
	if not GameState.spend_mana(OXY_Q_MANA):
		return false
	_decay_cd = OXY_Q_COOLDOWN
	add("oxygen", OXY_Q_GAIN)
	add("ph", PH_Q_PUSH)
	var oxy_player := get_tree().get_first_node_in_group("player") as Node3D
	if oxy_player != null:
		SkillFx.spawn(oxy_player.get_parent(), oxy_player.global_position, "oxygenate")
	EventBus.camera_shake_requested.emit(0.12, 0.14)
	changed.emit()
	return true


## Q：泥沼吞噬。花掉养分换回泥，并在脚下摊开一圈泥沼把敌人拖住。
## 消耗的是养分（输出资源），换的是泥（生存资源）—— 这就是泥人的取舍。
func cast_mud_feast() -> bool:
	if hero_id != "mud" or _decay_cd > 0.0:
		return false
	if value("humus") < MUD_Q_HUMUS_COST:
		return false
	if not GameState.spend_mana(MUD_Q_MANA):
		return false
	_decay_cd = MUD_Q_COOLDOWN
	add("humus", -MUD_Q_HUMUS_COST)
	add("mud", MUD_Q_GAIN)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		var element := Mage.primary_element()
		SkillFx.spawn(player.get_parent(), player.global_position, "mud_feast")
		var hits := 0
		for node in get_tree().get_nodes_in_group("enemy"):
			var enemy := node as Node3D
			if enemy == null or not enemy.has_method("take_damage"):
				continue
			var offset := enemy.global_position - player.global_position
			offset.y = 0.0
			if offset.length() > MUD_Q_RADIUS:
				continue
			var push := offset.normalized() if offset.length() > 0.001 else Vector3.ZERO
			var kind: Variant = enemy.get("element")
			var defender: int = kind if kind != null else -1
			var damage := MUD_Q_DAMAGE * PlayerEffects.damage_scale() \
					* Elements.effectiveness(element, defender)
			enemy.take_damage(damage, push, 1.5, Elements.effectiveness_color(element, defender))
			if enemy.has_method("apply_slow"):
				enemy.apply_slow(MUD_Q_SLOW, MUD_Q_SLOW_TIME)
			hits += 1
		if hits > 0:
			add("mud", MUD_Q_PER_HIT * hits)
		SkillRing.spawn(player.global_position, MUD_Q_RADIUS, Color(0.52, 0.42, 0.22))
	EventBus.camera_shake_requested.emit(0.18, 0.18)
	changed.emit()
	return true


## 骨刀斩杀了一只怪 —— **只有近距离击杀才算"换新骨"**：
## 骨龄被压回去，骨密度一起涨。远距离打死的不算（不调这个）。
func note_melee_kill() -> void:
	if hero_id != "skeleton":
		return
	add("bone_age", BONE_AGE_PER_KILL)
	add("bone_density", MELEE_BONE_GAIN)
	changed.emit()


## 每放一次骨刺（远程）骨密度掉一点。远程是吃老本，不是白打的。
func note_ranged_shot() -> void:
	if hero_id != "skeleton":
		return
	add("bone_density", -RANGED_DENSITY_COST)
	changed.emit()


## 击杀吞噬：近处杀死的怪直接吸掉（补泥多），远处只能舔到一点。
## 顺带攒养分 —— 泥人越打越肥，但养分同时也在把泥烤干。
func _on_enemy_died(_enemy: Node3D, at: Vector3) -> void:
	if hero_id != "mud":
		return
	add("humus", HUMUS_PER_KILL)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and at.distance_to(player.global_position) <= MUD_MELEE_RANGE:
		add("mud", MUD_KILL_NEAR)
	else:
		add("mud", MUD_KILL_FAR)
	changed.emit()


## 这位主角有没有"贴身斩杀"这套（决定施法那边要不要走骨刀分支）。
func has_melee() -> bool:
	return hero_id == "skeleton"


# ── O 大招（鲨鱼娘 / 骷髅人 / 泥人 / 火焰人 / 冰人）────────────────────


func has_ultimate() -> bool:
	return hero_id in ["shark", "skeleton", "mud", "flame", "frost"]


func ultimate_name() -> String:
	match hero_id:
		"shark":
			return "怒海狂涛"
		"skeleton":
			return "骨刺风暴"
		"mud":
			return "沼潮迸发"
		"flame":
			return "熔岩扇爆"
		"frost":
			return "冰川裂锋"
	return ""


func ultimate_cooldown_left() -> float:
	return _ult_cd


func ultimate_ready() -> bool:
	return has_ultimate() and _ult_cd <= 0.0


## O 键大招。成功返回 true：耗 ULT_MANA 法力、进 ULT_COOLDOWN 冷却；失败（没大 / 冷却中 / 死亡 / 没蓝）返回 false 且不进冷却。
func cast_ultimate() -> bool:
	if not has_ultimate() or _ult_cd > 0.0:
		return false
	if GameState.dead or GameState.unconscious:
		return false
	if not GameState.spend_mana(ULT_MANA):
		return false
	match hero_id:
		"shark":
			_shark_ultimate()
		"skeleton":
			_skeleton_ultimate()
		"mud":
			_mud_ultimate()
		"flame":
			_flame_ultimate()
		"frost":
			_frost_ultimate()
		_:
			return false
	_ult_cd = ULT_COOLDOWN
	changed.emit()
	return true


## 鲨鱼娘「怒海狂涛」：朝前方放一道水属性光波（150 伤害、射程 24m、宽 4m、击退 8）。
## 施放即把状态拉回来：含氧量补到至少 65（只补不扣），酸碱度中和到 50。
func _shark_ultimate() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var dir := _ult_direction(player)
	UltWave.spawn(player.global_position, dir, Elements.Kind.WATER,
			SHARK_ULT_DAMAGE * PlayerEffects.damage_scale(), SHARK_ULT_RANGE,
			SHARK_ULT_WIDTH * 0.5, SHARK_ULT_KNOCKBACK, UltWave.WATER_TEX)
	EventBus.camera_shake_requested.emit(0.45, 0.3)
	add("oxygen", maxf(0.0, SHARK_ULT_OXY_FLOOR - value("oxygen")))
	add("ph", SHARK_ULT_PH_RESET - value("ph"))


## 骷髅人「骨刺风暴」：朝前方放一道风属性光波（(105 + 骨密度×0.5) 伤害、射程 22m、宽 3.6m、击退 7）。
## 光波首次命中敌人时骨密度 +8（上限 100；没打中就不回骨）。
func _skeleton_ultimate() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var dir := _ult_direction(player)
	var power := SKELETON_ULT_DAMAGE + value("bone_density") * SKELETON_ULT_BONE_SCALE
	UltWave.spawn(player.global_position, dir, Elements.Kind.WIND,
			power * PlayerEffects.damage_scale(), SKELETON_ULT_RANGE,
			SKELETON_ULT_WIDTH * 0.5, SKELETON_ULT_KNOCKBACK, UltWave.BONE_TEX,
			Callable(self, "_on_skeleton_ult_hit"))
	EventBus.camera_shake_requested.emit(0.45, 0.3)


func _on_skeleton_ult_hit() -> void:
	add("bone_density", SKELETON_ULT_BONE_GAIN)


## 泥人「沼潮迸发」：以自己为圆心 8m 水属性 110 范围攻击；
## 命中至少一敌额外回泥 25（只回一次，add 自带 0~100 封顶）。Q 的泥沼逻辑完全独立。
func _mud_ultimate() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var element := Elements.Kind.WATER
	var hits := 0
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node3D
		if enemy == null or not enemy.has_method("take_damage"):
			continue
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		var offset := enemy.global_position - player.global_position
		if PlayerEffects.swimming:
			offset.z = 0.0
		else:
			offset.y = 0.0
		if offset.length() > MUD_ULT_RADIUS:
			continue
		var push := offset.normalized() if offset.length() > 0.001 else Vector3.ZERO
		var kind: Variant = enemy.get("element")
		var defender: int = kind if kind != null else -1
		var damage := MUD_ULT_DAMAGE * PlayerEffects.damage_scale() \
				* Elements.effectiveness(element, defender)
		enemy.take_damage(damage, push, MUD_ULT_KNOCKBACK,
				Elements.effectiveness_color(element, defender))
		hits += 1
	if hits > 0:
		add("mud", MUD_ULT_MUD_GAIN)
	if player.get_parent() != null:
		UltGroundFx.spawn(player.global_position, Vector3.FORWARD, MUD_ULT_RADIUS, MUD_ULT_TEX)
	EventBus.camera_shake_requested.emit(0.4, 0.28)


## 火焰人「熔岩扇爆」：朝最近敌人（无敌人时当前朝向）前方 120°、半径 12m 火属性 180 带击退；
## 扇形外的侧边和背后不命中。
func _flame_ultimate() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var dir := _ult_direction(player)
	var element := Elements.Kind.FIRE
	var cos_limit := cos(deg_to_rad(FLAME_ULT_HALF_DEGREES))
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node3D
		if enemy == null or not enemy.has_method("take_damage"):
			continue
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		var offset := enemy.global_position - player.global_position
		if PlayerEffects.swimming:
			offset.z = 0.0
		else:
			offset.y = 0.0
		var distance := offset.length()
		if distance > FLAME_ULT_RADIUS:
			continue
		if distance > 0.001 and dir.dot(offset / distance) < cos_limit:
			continue
		var push := offset.normalized() if distance > 0.001 else dir
		var kind: Variant = enemy.get("element")
		var defender: int = kind if kind != null else -1
		var damage := FLAME_ULT_DAMAGE * PlayerEffects.damage_scale() \
				* Elements.effectiveness(element, defender)
		enemy.take_damage(damage, push, FLAME_ULT_KNOCKBACK,
				Elements.effectiveness_color(element, defender))
	if player.get_parent() != null:
		UltGroundFx.spawn(player.global_position, dir, FLAME_ULT_RADIUS, FLAME_ULT_TEX)
	EventBus.camera_shake_requested.emit(0.45, 0.3)


## 冰人「冰川裂锋」：沿用 UltWave 的冰属性直线光波（140 伤害、长 26m、宽 5m、强击退 10）。
func _frost_ultimate() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var dir := _ult_direction(player)
	UltWave.spawn(player.global_position, dir, Elements.Kind.ICE,
			FROST_ULT_DAMAGE * PlayerEffects.damage_scale(), FROST_ULT_RANGE,
			FROST_ULT_WIDTH * 0.5, FROST_ULT_KNOCKBACK, UltWave.FROST_TEX,
			Callable(), true)
	EventBus.camera_shake_requested.emit(0.45, 0.3)


## 光波方向：优先朝 ULT_AIM_RANGE 内最近的敌人（X/Y 或 X/Z 平面距离）；没有敌人就朝玩家当前朝向
## （施法器 `_facing`）；再没有就 +X。
func _ult_direction(player: Node3D) -> Vector3:
	var swim := PlayerEffects.swimming
	var best: Node3D = null
	var best_d := ULT_AIM_RANGE
	for node in get_tree().get_nodes_in_group("enemy"):
		var e := node as Node3D
		if e == null or not e.has_method("take_damage"):
			continue
		if e.has_method("is_dead") and e.is_dead():
			continue
		var off := e.global_position - player.global_position
		if swim:
			off.z = 0.0
		else:
			off.y = 0.0
		var d := off.length()
		if d < 0.01 or d >= best_d:
			continue
		best_d = d
		best = e
	if best != null:
		var aim := best.global_position - player.global_position
		if swim:
			aim.z = 0.0
		else:
			aim.y = 0.0
		if aim.length() > 0.001:
			return aim.normalized()
	var caster := player.get_node_or_null("SpellCaster")
	if caster != null:
		var f: Variant = caster.get("_facing")
		if f is Vector3:
			var dv: Vector3 = f
			if swim:
				dv.z = 0.0
			else:
				dv.y = 0.0
			if dv.length() > 0.001:
				return dv.normalized()
	return Vector3.RIGHT


# ── 钩子：给别的系统读 ─────────────────────────────────────────────────


## 挨打时的伤害倍率。**骨密度越高减伤越多，但骨折的概率也跟着涨。**
## 每次挨打只调一次，所以骨折的随机判定就放这里。
func damage_taken_scale() -> float:
	if hero_id == "mud":
		# 泥越厚越抗打；但稀泥（湿度太高）会把减伤砍半。
		var reduction := MUD_ARMOR_MAX * (value("mud") / 100.0)
		if _severity("wet", true) > 0.0:
			reduction *= WET_SLOPPY_ARMOR_SCALE
		return clampf(1.0 - reduction, 1.0 - MUD_ARMOR_MAX, 1.0)
	if hero_id != "skeleton":
		return 1.0
	var v := value("bone_density")
	var reduction := 0.0
	if v <= BONE_MID:
		reduction = BONE_REDUCTION_MID * (v / BONE_MID)
	else:
		reduction = BONE_REDUCTION_MID \
				+ (BONE_REDUCTION_MAX - BONE_REDUCTION_MID) * ((v - BONE_MID) / BONE_MID)
	# 骨头太硬 = 太脆：超过适中之后，越硬越容易断
	var brittle := clampf((v - BONE_MID) / BONE_MID, 0.0, 1.0)
	if brittle > 0.0 and randf() < BONE_FRACTURE_CHANCE_MAX * brittle:
		_fracture()
	return clampf(1.0 - reduction, 1.0 - BONE_REDUCTION_MAX, 1.0)


func _fracture() -> void:
	_fracture_left = FRACTURE_TIME
	add("bone_density", -FRACTURE_DENSITY_LOSS)
	EventBus.camera_shake_requested.emit(0.35, 0.25)
	changed.emit()


func move_scale() -> float:
	if hero_id == "skeleton":
		var s := 1.0
		if _fracture_left > 0.0:
			s -= FRACTURE_MOVE_PENALTY
		s -= AGE_MOVE_PENALTY_MAX * _age_over()
		return maxf(0.1, s)
	if hero_id == "shark":
		# 缺氧 + 水太冷都会让游动变慢
		var wet := 1.0
		wet -= OXY_LOW_MOVE * _severity("oxygen", false)
		wet -= WATER_COLD_MOVE * _severity("water_temp", false)
		return maxf(0.1, wet)
	if hero_id == "mud":
		# 泥多就沉；稀泥还打滑。
		var heavy := 1.0
		heavy -= MUD_HEAVY_MOVE_MAX * (value("mud") / 100.0)
		heavy -= WET_SLOPPY_MOVE * _severity("wet", true)
		return maxf(0.1, heavy)
	return 1.0


func attack_scale() -> float:
	if hero_id == "skeleton":
		var s := 1.0
		if _fracture_left > 0.0:
			s -= FRACTURE_ATTACK_PENALTY
		return maxf(0.1, s)
	if hero_id == "shark":
		# 缺氧时张嘴都费劲：攻速一起降
		var wet := 1.0
		wet -= OXY_LOW_ATTACK * _severity("oxygen", false)
		wet -= WATER_COLD_ATTACK * _severity("water_temp", false)
		return maxf(0.1, wet)
	if hero_id == "mud":
		# 干裂了挥不动；养分足（发酵旺盛）出手快。
		var s := 1.0
		s -= WET_DRY_ATTACK * _severity("wet", false)
		s += HUMUS_ATTACK_MAX * (value("humus") / 100.0)
		return maxf(0.1, s)
	return 1.0


## 水温过高时施法冷却变慢（和森林的过热同一套手感）。
func cast_cooldown_scale() -> float:
	if hero_id == "shark":
		return 1.0 + WATER_HEAT_COOLDOWN * _severity("water_temp", true)
	return 1.0


## 变回凡人的时候交不出手 —— 攻击全被挡掉。
func can_attack() -> bool:
	if hero_id != "skeleton":
		return true
	return not _mortal


func is_mortal() -> bool:
	return _mortal


func fracture_left() -> float:
	return _fracture_left


func decay_ready() -> bool:
	return active() and _decay_cd <= 0.0


func decay_cooldown_left() -> float:
	return _decay_cd


## HUD 用：这位主角有没有一个 Q 技能、叫什么、还差多少秒。
## 三位主角的 Q 共用同一个冷却计时器（_decay_cd）。
func has_skill() -> bool:
	return hero_id in ["skeleton", "shark", "mud"]


func skill_name() -> String:
	match hero_id:
		"skeleton":
			return "腐坏"
		"shark":
			return "增压加氧"
		"mud":
			return "泥沼吞噬"
	return ""


func skill_cooldown_left() -> float:
	return _decay_cd


## Q 现在按得出来吗（泥人还额外要求养分够）。
func skill_ready() -> bool:
	if not has_skill():
		return false
	if hero_id == "mud":
		return _decay_cd <= 0.0 and value("humus") >= MUD_Q_HUMUS_COST
	return _decay_cd <= 0.0


## Q：腐坏魔法。把重生进度压回去，别让自己长成凡人。
func cast_decay() -> bool:
	if hero_id != "skeleton" or _decay_cd > 0.0:
		return false
	if not GameState.spend_mana(DECAY_MANA):
		return false
	_decay_cd = DECAY_COOLDOWN
	add("rebirth", -DECAY_SUPPRESS)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		SkillRing.spawn(player.global_position, DECAY_RADIUS, Color(0.46, 0.72, 0.38))
		SkillFx.spawn(player.get_parent(), player.global_position, "decay")
		# 顺手腐化一圈 —— 伤害很低，纯粹是"压场"
		for node in get_tree().get_nodes_in_group("enemy"):
			var enemy := node as Node3D
			if enemy == null or not enemy.has_method("take_damage"):
				continue
			var off := enemy.global_position - player.global_position
			off.y = 0.0
			if off.length() > DECAY_RADIUS:
				continue
			var push := off.normalized() if off.length() > 0.001 else Vector3.ZERO
			enemy.take_damage(DECAY_DAMAGE * PlayerEffects.temple_damage_scale(),
					push, 0.5, Color(0.5, 0.8, 0.4))
	changed.emit()
	return true


## 给 HUD 用的一行状态。
func status_text() -> String:
	if hero_id == "skeleton":
		var bones: PackedStringArray = []
		if _mortal:
			bones.append("凡人 · 不能攻击")
		elif _fracture_left > 0.0:
			bones.append("骨折 %.0fs" % _fracture_left)
		elif _age_over() > 0.0:
			bones.append("骨龄过高")
		return " · ".join(bones)
	if hero_id == "shark":
		var sea: PackedStringArray = []
		if _high_oxygen_severity() > 0.0:
			sea.append("气泡病")
		elif _severity("oxygen", false) > 0.0:
			sea.append("缺氧")
		if _severity("water_temp", true) > 0.0:
			sea.append("水温过高")
		elif _severity("water_temp", false) > 0.0:
			sea.append("水温过低")
		if _severity("ph", true) > 0.0:
			sea.append("过碱")
		elif _severity("ph", false) > 0.0:
			sea.append("过酸")
		return " · ".join(sea)
	if hero_id == "mud":
		var m: PackedStringArray = []
		if value("mud") <= 5.0:
			m.append("泥快没了")
		if _severity("wet", false) > 0.0:
			m.append("干裂")
		elif _severity("wet", true) > 0.0:
			m.append("稀泥")
		if value("humus") >= HUMUS_HOT:
			m.append("发酵过热")
		return " · ".join(m)
	return ""


## 骨龄超出阈值多少（0~1）。
func _age_over() -> float:
	return clampf((value("bone_age") - BONE_AGE_THRESHOLD)
			/ (100.0 - BONE_AGE_THRESHOLD), 0.0, 1.0)


# ── 存档 ───────────────────────────────────────────────────────────────


func to_dict() -> Dictionary:
	return {
		"hero_id": hero_id,
		"stats": stats.duplicate(),
		"fracture_left": _fracture_left,
		"mortal": _mortal,
	}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	var saved_id := str(data.get("hero_id", ""))
	if saved_id == "":
		return
	setup(saved_id)
	var saved: Variant = data.get("stats", null)
	if saved is Dictionary:
		for k in (saved as Dictionary):
			var id := str(k)
			if stats.has(id):
				stats[id] = clampf(float((saved as Dictionary)[k]), 0.0, 100.0)
	_fracture_left = maxf(0.0, float(data.get("fracture_left", 0.0)))
	_mortal = bool(data.get("mortal", false))
	changed.emit()
