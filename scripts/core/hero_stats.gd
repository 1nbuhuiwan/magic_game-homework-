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
	"bird": [
		{"id": "wing", "label": "翼力", "color": Color(0.90, 0.82, 0.56),
			"start": 50.0},
		{"id": "altitude", "label": "高度", "color": Color(0.66, 0.84, 0.98),
			"start": 50.0, "band": 15.0},
		{"id": "airflow", "label": "气流", "color": Color(0.72, 0.92, 0.78),
			"start": 50.0, "band": 15.0},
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

## ── 鸟人（天空） ─────────────────────────────────────────────────────
## 核心三角：**高度 = 安全 ↔ 输出**（飞高挨打少、但打不动；贴地打得狠、也挨得疼），
## **翼力 = 扇翅 / 滑翔的节奏**（移动和出手都耗，低速滑翔才回），
## **气流 = 高度自己往上飘还是往下沉**（风属性抬升、秘法压沉）。
const BIRD_WING_DRAIN_MOVE := 3.0    ## 全速扇翅每秒掉多少翼力
const BIRD_WING_DRAIN_ATTACK := 1.5  ## 每次出手额外掉多少翼力
const BIRD_WING_GAIN_GLIDE := 4.0    ## 滑翔（速度 < 35%）每秒回多少
const BIRD_WING_LOW_MOVE := 0.30     ## 翼力不足时移速最多降多少
const BIRD_WING_LOW_ATTACK := 0.30   ## 翼力不足时攻速最多降多少
const BIRD_FALL_TIME := 2.5          ## 翼力耗尽后的坠落时长
const BIRD_FALL_WING_BACK := 25.0    ## 坠落结束后回多少翼力

const BIRD_ALT_SINK := 1.5           ## 高度每秒自然下沉
const BIRD_ALT_FLAP := 3.0           ## 全速扇翅每秒抬升多少
const BIRD_ALT_HIGH_ARMOR := 0.45    ## 高空减伤最多多少（地面怪够不着）
const BIRD_ALT_HIGH_DAMAGE := 0.30   ## 高空输出最多降多少（够不着地面）
const BIRD_ALT_HIGH_ATTACK := 0.25   ## 高空攻速最多降多少
const BIRD_ALT_LOW_VULN := 0.20      ## 低空挨打最多多疼多少
const BIRD_ALT_LOW_DAMAGE := 0.40    ## 低空输出最多加多少
const BIRD_ALT_LOW_ATTACK := 0.30    ## 低空攻速最多加多少

const BIRD_AIR_LOW_SINK := 0.8       ## 下沉气流让高度掉得更快（按严重度）
const BIRD_AIR_HIGH_SINK := 0.7      ## 上升气流把下沉抵掉多少（按严重度）
const BIRD_AIR_DRIFT := 1.2          ## 气流每秒回正
const BIRD_AIR_PUSH := 0.7           ## 敌人每次命中推气流 = 这个 × 冲量（风 + / 秘法 −）

const BIRD_Q_COOLDOWN := 6.0
const BIRD_Q_MANA := 6.0
const BIRD_Q_WING_COST := 15.0       ## Q 俯冲要花多少翼力
const BIRD_Q_DROP := 30.0            ## Q 把高度直接压下去多少
const BIRD_Q_DAMAGE := 12.0          ## Q 落地一圈的伤害
const BIRD_Q_RADIUS := 3.5           ## Q 的落地半径
const BIRD_Q_DIVE_TIME := 4.0        ## 俯冲后的爆发持续
const BIRD_Q_DIVE_ATTACK := 0.30     ## 俯冲期间攻速加成
const BIRD_Q_DIVE_DAMAGE := 0.20     ## 俯冲期间伤害加成

var hero_id: String = ""
## id -> 当前值
var stats: Dictionary = {}
## id -> 定义（label / color）
var defs: Dictionary = {}

var _fracture_left := 0.0
var _decay_cd := 0.0
var _mortal := false
## 鸟人：坠落状态 / 俯冲爆发剩余时间
var _fallen := false
var _fall_left := 0.0
var _dive_left := 0.0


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
	_fallen = false
	_fall_left = 0.0
	_dive_left = 0.0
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
	if not active():
		return
	_fracture_left = maxf(0.0, _fracture_left - delta)
	_decay_cd = maxf(0.0, _decay_cd - delta)
	_dive_left = maxf(0.0, _dive_left - delta)
	match hero_id:
		"skeleton":
			_tick_skeleton(delta)
		"shark":
			_tick_shark(delta)
		"mud":
			_tick_mud(delta)
		"bird":
			_tick_bird(delta)
	if Input.is_action_just_pressed("hero_skill"):
		match hero_id:
			"skeleton":
				cast_decay()
			"shark":
				cast_oxygenate()
			"mud":
				cast_mud_feast()
			"bird":
				cast_dive()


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

func _tick_shark(delta: float) -> void:
	# 水温：每秒朝中性回正；敌人命中由 apply_element_hit() 推。
	_drift("water_temp", WATER_DRIFT * delta)
	# 含氧量：游得快就补、站着就掉；水冷补氧、水热掉氧。
	var speed_ratio := _player_speed_ratio()
	var oxy := lerpf(-OXY_DECAY, OXY_GAIN, clampf(speed_ratio / OXY_MOVE_MIN, 0.0, 1.0))
	oxy += OXY_COLD_GAIN * _severity("water_temp", false)
	oxy -= OXY_HEAT_LOSS * _severity("water_temp", true)
	add("oxygen", oxy * delta)
	# 酸碱度：慢慢回正。
	_drift("ph", PH_DRIFT * delta)
	# 持续掉血：气泡病 + 水温过高 + 过酸/过碱，都按出界严重度插值。
	var drain := OXY_BUBBLE_DRAIN * _severity("oxygen", true) \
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


## 鸟人：气流回正 / 翼力扇翅与滑翔 / 高度下沉与抬升。
func _tick_bird(delta: float) -> void:
	# 气流：每秒朝中性回正；敌人命中由 apply_element_hit() 推。
	_drift("airflow", BIRD_AIR_DRIFT * delta)
	var speed := _player_speed_ratio()
	# 翼力：扇翅（移动）消耗、滑翔（低速）回复；每次出手再由 note_attack() 扣一点。
	if speed > 0.35:
		add("wing", -BIRD_WING_DRAIN_MOVE * speed * delta)
	else:
		add("wing", BIRD_WING_GAIN_GLIDE * delta)
	# 翼力见底 → 坠落：强制贴地、交不出手，2.5 秒后回一截。
	if _fallen:
		_fall_left = maxf(0.0, _fall_left - delta)
		if _fall_left <= 0.0:
			_fallen = false
			add("wing", BIRD_FALL_WING_BACK)
			changed.emit()
	elif value("wing") <= 0.0:
		_fallen = true
		_fall_left = BIRD_FALL_TIME
		stats["altitude"] = 0.0
		EventBus.camera_shake_requested.emit(0.3, 0.2)
		changed.emit()
	# 高度：气流决定下沉速度，扇翅（移动）把它托起来。
	var air_low := _severity("airflow", false)
	var air_high := _severity("airflow", true)
	var sink := BIRD_ALT_SINK * (1.0 + BIRD_AIR_LOW_SINK * air_low - BIRD_AIR_HIGH_SINK * air_high)
	var flap := 0.0 if _fallen else BIRD_ALT_FLAP * speed
	add("altitude", (flap - sink) * delta)


## 鸟人的视觉离地高度（世界单位，0 = 贴地）。施法口与弹体贴图都读它，
## 保证"人在天上、法术从手上出来"是同一套高度。
func flight_height() -> float:
	if hero_id != "bird":
		return 0.0
	var t := clampf(value("altitude") / 100.0, 0.0, 1.0)
	return lerpf(0.15, 3.6, pow(t, 0.85))


## 当前移动速度占"正常移速"的比例（0~1）。含氧量就看它。
func _player_speed_ratio() -> float:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player == null:
		return 0.0
	var flat := Vector3(player.velocity.x, 0.0, player.velocity.z)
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
	elif hero_id == "bird":
		# 气流：风属性把鸟人往上托，秘法把它往下压。
		var d := 0.0
		match kind:
			Elements.Kind.WIND:
				d = 1.0
			Elements.Kind.ARCANE:
				d = -0.8
			Elements.Kind.DARK:
				d = -0.5
			_:
				return
		add("airflow", d * BIRD_AIR_PUSH * impulse)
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


## 鸟人每次出手都要扇一下翅膀：翼力 −1.5。
func note_attack() -> void:
	if hero_id != "bird":
		return
	add("wing", -BIRD_WING_DRAIN_ATTACK)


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
	if hero_id == "bird":
		# 飞得高，地面小怪够不着；贴地就吃满，还会多吃。
		var s := 1.0
		s -= BIRD_ALT_HIGH_ARMOR * _severity("altitude", true)
		s += BIRD_ALT_LOW_VULN * _severity("altitude", false)
		return clampf(s, 0.4, 1.4)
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
	if hero_id == "bird":
		# 翼力不足扇不动；坠落时几乎只能爬。
		var s := 1.0
		if _fallen:
			s -= 0.60
		else:
			s -= BIRD_WING_LOW_MOVE * _severity("wing", false)
		return maxf(0.1, s)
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
	if hero_id == "bird":
		# 贴地打得快、飞高挥空；翼力不足也挥不动；俯冲期间再加速。
		if _fallen:
			return 0.1
		var s := 1.0
		s -= BIRD_WING_LOW_ATTACK * _severity("wing", false)
		s -= BIRD_ALT_HIGH_ATTACK * _severity("altitude", true)
		s += BIRD_ALT_LOW_ATTACK * _severity("altitude", false)
		if _dive_left > 0.0:
			s += BIRD_Q_DIVE_ATTACK
		return maxf(0.1, s)
	return 1.0


## 鸟人的伤害倍率：飞得低打得狠、飞得高打不动；俯冲期间再加成。
func damage_scale() -> float:
	if hero_id != "bird":
		return 1.0
	var s := 1.0
	s *= 1.0 - BIRD_ALT_HIGH_DAMAGE * _severity("altitude", true)
	s *= 1.0 + BIRD_ALT_LOW_DAMAGE * _severity("altitude", false)
	if _dive_left > 0.0:
		s *= 1.0 + BIRD_Q_DIVE_DAMAGE
	return s


## 水温过高时施法冷却变慢（和森林的过热同一套手感）。
func cast_cooldown_scale() -> float:
	if hero_id == "shark":
		return 1.0 + WATER_HEAT_COOLDOWN * _severity("water_temp", true)
	return 1.0


## 变回凡人的时候交不出手 —— 攻击全被挡掉。
func can_attack() -> bool:
	if hero_id == "bird":
		return not _fallen      # 坠落期间交不出手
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
	return hero_id in ["skeleton", "shark", "mud", "bird"]


func skill_name() -> String:
	match hero_id:
		"skeleton":
			return "腐坏"
		"shark":
			return "增压加氧"
		"mud":
			return "泥沼吞噬"
		"bird":
			return "俯冲"
	return ""


func skill_cooldown_left() -> float:
	return _decay_cd


## Q 现在按得出来吗（泥人还额外要求养分够）。
func skill_ready() -> bool:
	if not has_skill():
		return false
	if hero_id == "mud":
		return _decay_cd <= 0.0 and value("humus") >= MUD_Q_HUMUS_COST
	if hero_id == "bird":
		return _decay_cd <= 0.0 and not _fallen \
				and value("wing") >= BIRD_Q_WING_COST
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
			enemy.take_damage(DECAY_DAMAGE, push, 0.5, Color(0.5, 0.8, 0.4))
	changed.emit()
	return true


## Q：俯冲。主动把高度压下去换一段爆发：落地一圈伤害 + 4 秒攻速/伤害加成。
## 代价是翼力和低空的脆弱 —— 俯冲是「主动选择危险」。
func cast_dive() -> bool:
	if hero_id != "bird" or _decay_cd > 0.0 or _fallen:
		return false
	if value("wing") < BIRD_Q_WING_COST:
		return false
	if not GameState.spend_mana(BIRD_Q_MANA):
		return false
	_decay_cd = BIRD_Q_COOLDOWN
	_dive_left = BIRD_Q_DIVE_TIME
	add("wing", -BIRD_Q_WING_COST)
	add("altitude", -BIRD_Q_DROP)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		var element := Mage.primary_element()
		for node in get_tree().get_nodes_in_group("enemy"):
			var enemy := node as Node3D
			if enemy == null or not enemy.has_method("take_damage"):
				continue
			var off := enemy.global_position - player.global_position
			off.y = 0.0
			if off.length() > BIRD_Q_RADIUS:
				continue
			var push := off.normalized() if off.length() > 0.001 else Vector3.ZERO
			var kind: Variant = enemy.get("element")
			var defender: int = kind if kind != null else -1
			var damage := BIRD_Q_DAMAGE * PlayerEffects.damage_scale() \
					* Elements.effectiveness(element, defender)
			enemy.take_damage(damage, push, 4.0, Elements.effectiveness_color(element, defender))
		SkillRing.spawn(player.global_position, BIRD_Q_RADIUS, Color(0.72, 0.86, 1.0))
	EventBus.camera_shake_requested.emit(0.22, 0.18)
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
		if _severity("oxygen", true) > 0.0:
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
	if hero_id == "bird":
		var air: PackedStringArray = []
		if _fallen:
			air.append("坠落")
		elif _severity("wing", false) > 0.0:
			air.append("翼力不足")
		if _severity("altitude", true) > 0.0:
			air.append("高空")
		elif _severity("altitude", false) > 0.0:
			air.append("低空")
		if _severity("airflow", true) > 0.0:
			air.append("上升气流")
		elif _severity("airflow", false) > 0.0:
			air.append("下沉气流")
		if _dive_left > 0.0:
			air.append("俯冲 %.1fs" % _dive_left)
		return " · ".join(air)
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
		"fallen": _fallen,
		"fall_left": _fall_left,
		"dive_left": _dive_left,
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
	_fallen = bool(data.get("fallen", false))
	_fall_left = maxf(0.0, float(data.get("fall_left", 0.0)))
	_dive_left = maxf(0.0, float(data.get("dive_left", 0.0)))
	changed.emit()
