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

var hero_id: String = ""
## id -> 当前值
var stats: Dictionary = {}
## id -> 定义（label / color）
var defs: Dictionary = {}

var _fracture_left := 0.0
var _decay_cd := 0.0
var _mortal := false


## 进维度时调。传 "" 或森林那种没有专属数值的维度 = 整套关掉。
func setup(new_hero: String) -> void:
	hero_id = new_hero
	stats.clear()
	defs.clear()
	_fracture_left = 0.0
	_decay_cd = 0.0
	_mortal = false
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


# ── 每秒 ───────────────────────────────────────────────────────────────


func _process(delta: float) -> void:
	if not active():
		return
	_fracture_left = maxf(0.0, _fracture_left - delta)
	_decay_cd = maxf(0.0, _decay_cd - delta)
	match hero_id:
		"skeleton":
			_tick_skeleton(delta)
		"shark":
			_tick_shark(delta)
	if Input.is_action_just_pressed("hero_skill"):
		match hero_id:
			"skeleton":
				cast_decay()
			"shark":
				cast_oxygenate()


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
	if hero_id != "shark" or impulse <= 0.0:
		return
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


## 这位主角有没有"贴身斩杀"这套（决定施法那边要不要走骨刀分支）。
func has_melee() -> bool:
	return hero_id == "skeleton"


# ── 钩子：给别的系统读 ─────────────────────────────────────────────────


## 挨打时的伤害倍率。**骨密度越高减伤越多，但骨折的概率也跟着涨。**
## 每次挨打只调一次，所以骨折的随机判定就放这里。
func damage_taken_scale() -> float:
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
