extends Node
## 限时状态管理器。
##
## 目前只挂了精神的两端：崩溃和亢奋。结构是通用的，
## 以后温度或湿度要做"爆发—后遗症"直接加一条就行。

const COLLAPSE := "collapse"  ## 精神过低：爆发，然后昏迷
const FRENZY := "frenzy"      ## 精神过高：亢奋，然后疲劳

## 亢奋期间每秒扣多少血（"少量"）。
const FRENZY_HP_DRAIN := 1.5

var states: Dictionary = {}


func _ready() -> void:
	# 参数：id、进行中显示名、后遗症显示名、持续、后遗症持续
	_add(TimedState.new(COLLAPSE, "崩溃", "昏迷", 10.0, 2.5))
	_add(TimedState.new(FRENZY, "亢奋", "疲劳", 10.0, 8.0))


func _process(delta: float) -> void:
	for state: TimedState in states.values():
		state.tick(delta)
	_check_triggers()
	if is_active(FRENZY):
		GameState.damage_player(FRENZY_HP_DRAIN * delta)


func get_state(id: String) -> TimedState:
	return states.get(id) as TimedState


func is_active(id: String) -> bool:
	var state := get_state(id)
	return state != null and state.is_active()


func is_aftermath(id: String) -> bool:
	var state := get_state(id)
	return state != null and state.is_aftermath()


## 崩溃的后遗症就是昏迷：不能走也不能施法。
func is_stunned() -> bool:
	return is_aftermath(COLLAPSE)


## HUD 用：当前所有正在生效的状态，返回 [{名字, 剩余秒数, 是不是后遗症}]。
func active_report() -> Array:
	var report: Array = []
	for state: TimedState in states.values():
		if state.is_idle():
			continue
		report.append({
			"name": state.phase_name(),
			"remaining": state.remaining,
			"aftermath": state.is_aftermath(),
		})
	return report


func reset() -> void:
	for state: TimedState in states.values():
		state.phase = TimedState.Phase.IDLE
		state.remaining = 0.0
		state.armed = true


func _add(state: TimedState) -> void:
	states[state.id] = state


func _check_triggers() -> void:
	var sanity := Survival.get_stat(Survival.SANITY)
	if sanity == null:
		return
	# 回到安全区就重新武装，这样才能再来一次。
	var in_band := sanity.in_band()
	for state: TimedState in states.values():
		if in_band:
			state.rearm()
	if sanity.under_severity() > 0.0:
		_try_trigger(COLLAPSE)
	if sanity.over_severity() > 0.0:
		_try_trigger(FRENZY)


func _try_trigger(id: String) -> void:
	var state := get_state(id)
	if state != null and state.is_idle() and state.armed:
		state.trigger()
