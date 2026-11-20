extends Node3D
## 圣殿：每个维度终点的最终 BOSS 场景。
## 玩家保持来源维度的主角/操作；维度能力在这里生效；通关维度越多 BOSS 越弱。

const BOSS_SCENE := preload("res://scenes/enemies/boss_bear.tscn")

@onready var enemies: Node3D = $Enemies

var phase: int = 1
var time_left: float = 0.0
var difficulty: float = 0.0
var _boss: Node3D = null


func is_new_forest() -> bool:
	return false


func _ready() -> void:
	add_to_group("level")
	TempleProgress.in_temple = true
	TempleProgress.apply_to_player()
	var boss := BOSS_SCENE.instantiate() as Node3D
	boss.set("power_scale", TempleProgress.boss_power_scale())
	enemies.add_child(boss)
	boss.global_position = Vector3(0, 0, 14)
	_boss = boss
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.temple_reached.emit()


func _exit_tree() -> void:
	TempleProgress.leave_temple()


func _on_enemy_died(enemy: Node3D, _at: Vector3) -> void:
	if enemy != _boss:
		return
	phase = 2
	EventBus.camera_shake_requested.emit(0.6, 0.5)
	if not TempleProgress.is_cleared(TempleProgress.source_dimension):
		TempleProgress.mark_cleared(TempleProgress.source_dimension)
	SaveSystem.save_game()
