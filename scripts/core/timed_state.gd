class_name TimedState
extends RefCounted
## 一个"限时爆发 + 之后的后遗症"。
##
## 精神崩溃和亢奋都是这个结构：数值一越界先给你 10 秒的强力效果，
## 时间到了再罚你一段（昏迷 / 疲劳）。
##
## 关键规则：**罚完之后必须等数值回到安全区，才允许再次触发**。
## 否则数值一直压在界外就会无限循环触发，玩家永远没有喘息的机会。

enum Phase { IDLE, ACTIVE, AFTERMATH }

var id: String
var display_name: String
var aftermath_name: String

var active_duration: float = 10.0
var aftermath_duration: float = 3.0

var phase: int = Phase.IDLE
var remaining: float = 0.0
## 触发过一次之后，要先回到安全区才会重新武装。
var armed: bool = true


func _init(p_id: String, p_name: String, p_aftermath: String,
		p_active: float, p_aftermath_duration: float) -> void:
	id = p_id
	display_name = p_name
	aftermath_name = p_aftermath
	active_duration = p_active
	aftermath_duration = p_aftermath_duration


func tick(delta: float) -> void:
	if phase == Phase.IDLE:
		return
	remaining -= delta
	if remaining > 0.0:
		return
	if phase == Phase.ACTIVE:
		phase = Phase.AFTERMATH
		remaining = aftermath_duration
	else:
		phase = Phase.IDLE
		remaining = 0.0


func trigger() -> void:
	phase = Phase.ACTIVE
	remaining = active_duration
	armed = false


func rearm() -> void:
	armed = true


func is_active() -> bool:
	return phase == Phase.ACTIVE


func is_aftermath() -> bool:
	return phase == Phase.AFTERMATH


func is_idle() -> bool:
	return phase == Phase.IDLE


## HUD 上要显示的状态名，没有状态就返回空串。
func phase_name() -> String:
	match phase:
		Phase.ACTIVE:
			return display_name
		Phase.AFTERMATH:
			return aftermath_name
	return ""
