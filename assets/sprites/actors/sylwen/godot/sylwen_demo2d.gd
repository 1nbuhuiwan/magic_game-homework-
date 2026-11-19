# Sylwen demo controller - route B (runtime skeleton).
# Keys: 1 = idle, 2 = walk, 3 = attack, A = flip facing.

extends Node2D

@onready var rig = $SylwenRig

func _ready() -> void:
	rig.play("idle")

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1:
			rig.play("idle")
		KEY_2:
			rig.play("walk")
		KEY_3:
			rig.play("attack")
		KEY_A:
			rig.set_facing_right(false)
