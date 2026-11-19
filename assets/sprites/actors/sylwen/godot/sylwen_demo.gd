# Sylwen demo controller - route A (full-body frames).
# Keys: 1 = idle, 2 = walk, 3 = attack, 4 = death, A = flip facing.

extends Node3D

@onready var spr: AnimatedSprite3D = $SylwenSprite

func _ready() -> void:
	spr.play("idle")

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1:
			spr.play("idle")
		KEY_2:
			spr.play("walk")
		KEY_3:
			spr.play("attack")
		KEY_4:
			spr.play("death")
		KEY_A:
			spr.flip_h = not spr.flip_h
