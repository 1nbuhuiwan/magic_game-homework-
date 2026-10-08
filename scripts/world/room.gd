extends Node3D
## 主角自己的房间。
##
## 第一关打完、被那个「？？？」打晕之后，人就醒在这儿。
## 所以这里做两件事：
##   1. **把梦里的东西全清掉** —— 等级、经验、击杀、三条数值、
##      状态、技能冷却，全部回到初始。梦醒了就不该带着梦里的伤。
##   2. **停掉生存数值的漂移** —— 屋里没天气，站着不该失温。
##
## 朝向镇上的门在房间南边（ExitDoor）。

@export var wake_dialogue: String = "wake_up"
## 剧情开关：醒过了就不再重放这段独白。
const WOKE_FLAG := "woke_up"
## 醒过来之后隔多久开口。给镜头一点时间停稳。
@export var wake_delay: float = 0.9
## 太阳角度。必须显式设：DirectionalLight3D 默认朝 -Z 平射，
## 地面收不到直射光，屋里会暗成一团。
@export var sun_rotation_degrees: Vector3 = Vector3(-52.0, -40.0, 0.0)

@onready var sun: DirectionalLight3D = $Sun


func _ready() -> void:
	sun.rotation_degrees = sun_rotation_degrees
	_wake_up()


func _wake_up() -> void:
	# 屋里是安全的，三条数值不再自己漂
	Survival.active = false
	Statuses.reset()
	# 从镇上再走进来，不该把"醒过来"这段又念一遍。
	# 只有第一次（也就是从梦里的关卡醒过来那次）才重置 + 说话。
	if GameState.has_flag(WOKE_FLAG):
		return
	# 醒过来清掉的是"梦里的伤"：血、蓝、三条数值、状态。
	# **等级和经验留着** —— 那是主角真学到的东西，不是梦。
	GameState.reset_run()
	Survival.reset()
	Skills.reset()
	GameState.set_flag(WOKE_FLAG, true)
	await get_tree().create_timer(wake_delay).timeout
	if not is_inside_tree():
		return
	DialogueSystem.start(wake_dialogue)
