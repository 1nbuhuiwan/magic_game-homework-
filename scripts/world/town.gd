extends Node3D
## 落叶镇。主角醒来的地方，也是后面的剧情枢纽。
##
## 现在镇子还是空的：几间房子、一口井、一块路牌，主角的家能进。
## NPC 和商店留到后面 —— 接口（Door / Interactable）已经在了。
##
## 和屋里一样，镇上是安全区，生存数值不漂。

## 太阳角度。**必须显式设** —— DirectionalLight3D 默认朝 -Z 平射，
## 地面法线朝上，一点直射光都收不到，整个镇子会只剩环境光，暗得发绿。
@export var sun_rotation_degrees: Vector3 = Vector3(-52.0, -38.0, 0.0)

@onready var sun: DirectionalLight3D = $Sun


func _ready() -> void:
	sun.rotation_degrees = sun_rotation_degrees
	Survival.active = false
	# 镇子里不该有残血或者残留状态
	Statuses.reset()
