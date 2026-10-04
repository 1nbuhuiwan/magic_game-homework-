class_name SurvivalStat
extends RefCounted
## 一条生存数值（温度 / 湿度 / 精神）。
##
## 模型是"中间安全区"：值落在 [下边界, 上边界] 之内算正常，出界越远惩罚越重。
## 上下边界随等级一起变宽 —— 也就是等级越高越耐受。
##
## 这个类是纯数据，不认识任何玩法。它只回答两件事：
## "我出界了吗"、"出界多严重"（0~1）。
## 至于这个严重程度翻译成移速、冷却还是别的，由消费方自己决定。

var id: String
var display_name: String
var value: float = 50.0
var neutral: float = 50.0

## 出界时显示在 HUD 上的名字。
var over_name: String = "偏高"
var under_name: String = "偏低"

## HUD 上这根条的颜色：低端 / 中段 / 高端。
var color_low: Color = Color(0.34, 0.6, 1.0)
var color_mid: Color = Color(0.74, 0.78, 0.84)
var color_high: Color = Color(1.0, 0.5, 0.24)

## 1 级时安全区的半宽。15 表示 [35, 65]。
var base_tolerance: float = 15.0
## 每升一级，边界往外让多少。
var tolerance_per_level: float = 1.2
## 半宽上限，防止后期完全免疫。
var tolerance_cap: float = 30.0
## 当前法师带来的额外半宽，可以为负。
var tolerance_bonus: float = 0.0

## 外部对这条数值的"响应倍率"。湿度大时温度变化会变慢 —— 由 Survival 每帧设置。
## 同时作用于自然回正和外部推动：所以又湿又冷时，你既难被烤热，也难缓过来。
var response_scale: float = 1.0
## 每秒自动往 neutral 回正多少。刻意调慢：主动推动才是主要变量。
var drift_rate: float = 1.2

var _level: int = 1


func _init(p_id: String, p_display_name: String, p_neutral: float = 50.0) -> void:
	id = p_id
	display_name = p_display_name
	neutral = p_neutral
	value = p_neutral


func tolerance() -> float:
	var base := base_tolerance + minf(tolerance_per_level * float(_level - 1), tolerance_cap)
	# 下限兜一下，别让某个法师把安全区压没。
	return maxf(2.0, base + tolerance_bonus)


func lower_bound() -> float:
	return neutral - tolerance()


func upper_bound() -> float:
	return neutral + tolerance()


func set_level(level: int) -> void:
	_level = maxi(1, level)


func level() -> int:
	return _level


func in_band() -> bool:
	return value >= lower_bound() and value <= upper_bound()


func tick(delta: float) -> void:
	value = move_toward(value, neutral, drift_rate * response_scale * delta)


## 正数升温，负数降温。
func push(amount: float) -> void:
	value = clampf(value + amount * response_scale, 0.0, 100.0)


## 超过上边界的严重程度：0 = 刚好压线，1 = 顶到头。
func over_severity() -> float:
	return _severity(value - upper_bound(), 100.0 - upper_bound())


## 低于下边界的严重程度。
func under_severity() -> float:
	return _severity(lower_bound() - value, lower_bound())


func _severity(overflow: float, span: float) -> float:
	if overflow <= 0.0:
		return 0.0
	return clampf(overflow / maxf(span, 0.001), 0.0, 1.0)
