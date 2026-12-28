extends Node
## 生存数值系统。
##
## 现在只挂了温度。要加湿度和精神，就在 _build_stats() 里加一条，
## 再给消费方接上对应的惩罚 —— 数据结构和边界规则完全一样，不用改别的。
##
## 取用方式：Survival.temperature().over_severity()
## 故意不做成信号：这是每帧都在变的连续值，消费方直接轮询更简单也不容易错。

const TEMPERATURE := "temperature"
const HUMIDITY := "humidity"
const SANITY := "sanity"

## 过热时每秒掉多少血（按严重程度缩放）。
const HEAT_DAMAGE_RATE := 3.0
## 过热时每秒往"干"的方向抽多少湿度（按严重程度缩放）。
## 注意这是个正反馈：越热越干 → 越干越怕火 → 更容易过热。刻意调小，别让它失控。
const HEAT_DRY_RATE := 1.4
## 每击杀一个敌人回多少精神。打得越凶越不容易崩。
const SANITY_PER_KILL := 2.5

## 湿度当温度的阻尼器：
## 水比热大，湿的时候温度变化慢；干燥的空气一点火星就着，变化快。
const WET_TEMPERATURE_DAMPING := 0.5   ## 最湿时温度变化只剩 50%
const DRY_TEMPERATURE_AMPLIFY := 0.6   ## 最干时温度变化放大到 160%

var stats: Dictionary = {}
## 关掉之后三条数值都不再随时间漂移。
## 镇上和屋里没有天气、也没有危险，不该站在自己房间里失温。
var active: bool = true


func _ready() -> void:
	_build_stats()
	EventBus.player_leveled_up.connect(_on_leveled_up)
	EventBus.enemy_died.connect(_on_enemy_died)


func _process(delta: float) -> void:
	if not active:
		return
	_apply_couplings()
	for stat: SurvivalStat in stats.values():
		stat.tick(delta)
	_apply_cross_effects(delta)


func get_stat(id: String) -> SurvivalStat:
	return stats.get(id) as SurvivalStat


func temperature() -> SurvivalStat:
	return get_stat(TEMPERATURE)


func push(id: String, amount: float) -> void:
	# 关掉的时候连"推"也一起关：不然数值会在背地里漂，
	# 玩家看不到（维度主角压根不显示这三条），惩罚却照吃。
	if not active:
		return
	var stat := get_stat(id)
	if stat == null or is_zero_approx(amount):
		return
	stat.push(amount)


func reset() -> void:
	for stat: SurvivalStat in stats.values():
		stat.value = stat.neutral
		stat.set_level(GameState.level)


func to_dict() -> Dictionary:
	var data := {}
	for id in stats:
		data[id] = stats[id].value
	return data


func from_dict(data: Dictionary) -> void:
	for id in stats:
		if data.has(id):
			stats[id].value = clampf(float(data[id]), 0.0, 100.0)
	# 耐受半宽跟着等级走：读档不会发 player_leveled_up 信号，
	# 不在这里补 set_level 的话，10 级存档会用 1 级的耐受（审查 S7）。
	for id in stats:
		stats[id].set_level(GameState.level)


func _build_stats() -> void:
	stats.clear()

	# 温度：火 ↑，风 ↓。
	# 过热 → 掉血 + 抽干湿度 + 法术变慢；失温 → 移速和攻速一起降。
	var temperature := SurvivalStat.new(TEMPERATURE, "温度")
	temperature.base_tolerance = 15.0
	temperature.tolerance_per_level = 1.2
	temperature.tolerance_cap = 30.0
	temperature.drift_rate = 1.2
	temperature.over_name = "过热"
	temperature.under_name = "失温"
	temperature.color_low = Color(0.34, 0.6, 1.0)
	temperature.color_mid = Color(0.74, 0.78, 0.84)
	temperature.color_high = Color(1.0, 0.5, 0.24)
	stats[TEMPERATURE] = temperature

	# 湿度：冰 ↓，水 ↑。
	# 过湿 → 法术打滑、散射变大；过干 → 易燃，受火属性的推动和伤害放大。
	var humidity := SurvivalStat.new(HUMIDITY, "湿度")
	humidity.base_tolerance = 20.0
	humidity.tolerance_per_level = 1.5
	humidity.tolerance_cap = 32.0
	humidity.drift_rate = 1.0
	humidity.over_name = "过湿"
	humidity.under_name = "过干"
	humidity.color_low = Color(0.9, 0.62, 0.3)
	humidity.color_mid = Color(0.74, 0.78, 0.84)
	humidity.color_high = Color(0.32, 0.58, 1.0)
	stats[HUMIDITY] = humidity

	# 精神：暗 ↓，击杀 ↑。
	# 崩溃 → 法术有概率失手 + 看见幻影；狂热 → 攻速快但挨打更疼。
	# 回正刻意比别的慢：精神应该是有惯性的。
	var sanity := SurvivalStat.new(SANITY, "精神")
	sanity.base_tolerance = 18.0
	sanity.tolerance_per_level = 1.0
	sanity.tolerance_cap = 25.0
	sanity.drift_rate = 0.6
	sanity.over_name = "狂热"
	sanity.under_name = "崩溃"
	sanity.color_low = Color(0.5, 0.34, 0.66)
	sanity.color_mid = Color(0.74, 0.78, 0.84)
	sanity.color_high = Color(1.0, 0.46, 0.62)
	stats[SANITY] = sanity


## 数值之间的连锁反应。目前只有"过热把身体烤干"这一条。
func _apply_cross_effects(delta: float) -> void:
	var heat := get_stat(TEMPERATURE).over_severity()
	if heat <= 0.0:
		return
	GameState.damage_player(HEAT_DAMAGE_RATE * heat * delta)
	push(HUMIDITY, -HEAT_DRY_RATE * heat * delta)


## 湿度 → 温度的耦合：湿度越大，温度变化越迟钝。
## 这条是双向的，所以它不是单纯的惩罚 —— 湿能护住你不过热，也拖住你回不了温。
func _apply_couplings() -> void:
	var humidity := get_stat(HUMIDITY)
	var temperature := get_stat(TEMPERATURE)
	if humidity == null or temperature == null:
		return
	var span := maxf(humidity.neutral, 0.001)
	var wet := clampf((humidity.value - humidity.neutral) / span, 0.0, 1.0)
	var dry := clampf((humidity.neutral - humidity.value) / span, 0.0, 1.0)
	temperature.response_scale = 1.0 - WET_TEMPERATURE_DAMPING * wet \
			+ DRY_TEMPERATURE_AMPLIFY * dry


func _on_enemy_died(_enemy: Node3D, _at: Vector3) -> void:
	push(SANITY, SANITY_PER_KILL)


func _on_leveled_up(level: int) -> void:
	# 升级 = 耐受变宽，上下边界同时往外让。
	for stat: SurvivalStat in stats.values():
		stat.set_level(level)
