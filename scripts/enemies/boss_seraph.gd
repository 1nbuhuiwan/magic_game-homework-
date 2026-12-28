extends "res://scripts/enemies/boss_bear.gd"
## 圣殿最终 BOSS「六翼太阳审判者」—— **简易版**（2026-12-22）。
##
## 美术：assets/sprites/monsters/boss_bear/temple/（128×128，8 个动作，
## special_slam = 举锤砸地、special_roar = 张开双翼的圣光震荡）。
## 机制**先沿用**森林巨熊那一套（砸地 + 咆哮 + 贴身），只是数值/范围略大；
## 特化招式（审判天平 / 圣光柱 / 召唤羽翼等）留到后续设计 —— 要改就改这个文件
## 或继承覆盖 _choose_special / _slam_impact / _roar_blast。

@export var display_name: String = "六翼太阳审判者"


func _enter(next: int, duration: float, kind: int) -> void:
	super._enter(next, duration, kind)
	# 新美术是白 / 金 / 青，不要被元素色染成紫色（tint_sprite 已在场景里关掉；
	# 父类 _enter 这里直接写的是 Elements.tint(element)）
	if next == State.CHASE or next == State.RECOVER:
		sprite.modulate = Color.WHITE
