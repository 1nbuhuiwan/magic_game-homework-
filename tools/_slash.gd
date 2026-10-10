extends Node
## 临时：进沙漠、贴脸放一只怪、手动砍一刀，拍下斩击特效。
const LEVEL := "res://scenes/world/dimension_level.tscn"
var frames := 0
var _caster: Node

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	Dimensions.select("desert")
	Mage.set_hero(Dimensions.hero_mage("desert"))
	HeroStats.setup("skeleton")
	GameState.reset_all()
	get_tree().change_scene_to_file(LEVEL)

func _process(_d: float) -> void:
	frames += 1
	if frames == 30:
		var player := get_tree().get_first_node_in_group("player") as Node3D
		var enemy: Node3D = load("res://scenes/enemies/slime.tscn").instantiate()
		get_tree().current_scene.add_child(enemy)
		enemy.global_position = player.global_position + Vector3(2.0, 0.0, 0.8)
		enemy.health = 500.0
		_caster = player.get_node("SpellCaster")
	elif frames == 40:
		_caster._swing_cd = 0.0
		_caster._melee_swing()
	elif frames == 44:
		get_viewport().get_texture().get_image().save_png("user://_slash.png")
		print("[截图] user://_slash.png")
	elif frames == 50:
		get_tree().quit()
