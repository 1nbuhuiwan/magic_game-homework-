extends Node3D
## 圣殿：每个维度终点的最终 BOSS 场景。
## 玩家保持来源维度的主角/操作；维度能力在这里生效；通关维度越多 BOSS 越弱。
## 2026-12-22：地图换成 3D 的「六日大教堂 · 太阳中殿」（SolarNave.glb，见 temple_world.gd），
## BOSS 换成新美术「六翼太阳审判者」——机制先沿用巨熊那套（简易版，后续再特化）。

const BOSS_SCENE := preload("res://scenes/enemies/boss_seraph.tscn")
## BOSS 出生点：祭坛台阶前的场地上（竞技场可走范围约 x∈[-13,13]、z∈[-13,13]）
const BOSS_SPAWN := Vector3(0.0, 0.0, -3.5)

@onready var enemies: Node3D = $Enemies

var phase: int = 1
var time_left: float = 0.0
var difficulty: float = 0.0
var _boss: Node3D = null


func is_new_forest() -> bool:
	return false


## 小地图边界 = 3D 中殿模型的地面范围（36×36，见 SolarNave.glb 的 Battle floor）
func minimap_bounds() -> Rect2:
	return Rect2(-18.0, -18.0, 36.0, 36.0)


func _ready() -> void:
	add_to_group("level")
	TempleProgress.in_temple = true
	TempleProgress.apply_to_player()
	var boss := BOSS_SCENE.instantiate() as Node3D
	boss.set("power_scale", TempleProgress.boss_power_scale())
	enemies.add_child(boss)
	boss.global_position = BOSS_SPAWN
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
	TempleProgress.mark_temple_cleared()
	if not TempleProgress.is_cleared(TempleProgress.source_dimension):
		TempleProgress.mark_cleared(TempleProgress.source_dimension)
	SaveSystem.save_game()
	_show_victory()


func _show_victory() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var rect := ColorRect.new()
	rect.color = Color(0.02, 0.01, 0.05, 0.62)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(rect)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	layer.add_child(box)
	var title := Label.new()
	title.text = "圣殿 · 通关"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
	box.add_child(title)
	var detail := Label.new()
	detail.text = "已通关 %d 个维度 · 圣殿已通关" % TempleProgress.cleared_count()
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_theme_font_size_override("font_size", 20)
	box.add_child(detail)
	var button := Button.new()
	button.text = "回维度界面"
	button.custom_minimum_size = Vector2(180, 44)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(_return_to_dimension_menu)
	box.add_child(button)


func _return_to_dimension_menu() -> void:
	TempleProgress.leave_temple()
	SceneRouter.go_to("res://scenes/ui/dimension_menu.tscn", 0.2)
