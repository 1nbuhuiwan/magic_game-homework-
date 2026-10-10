extends Node
## 临时：把七个维度各进一次，各拍一张（写到 user://）。
const IDS := ["desert", "ocean", "swamp", "volcano", "glacier", "sky", "dungeon"]
const LEVEL := "res://scenes/world/dimension_level.tscn"
var frames := 0
var idx := -1

func _ready() -> void:
	# change_scene_to_file 会把 current_scene 释放掉。
	# 这个工具自己就是主场景，直接换会把工具也一起删了 ——
	# 先塞一个空节点当 current_scene，换场景时牺牲的是它。
	_setup.call_deferred()

func _setup() -> void:
	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder

func _process(_d: float) -> void:
	frames += 1
	if frames < 10:
		return
	var phase := (frames - 10) % 16
	if phase == 0:
		idx += 1
		if idx >= IDS.size():
			get_tree().quit()
			return
		var id: String = IDS[idx]
		Dimensions.select(id)
		Mage.set_hero(Dimensions.hero_mage(id))
		GameState.reset_all()
		get_tree().change_scene_to_file(LEVEL)
	elif phase == 12:
		var id: String = IDS[idx]
		get_viewport().get_texture().get_image().save_png("user://dim_%s.png" % id)
		print("[拍] %s（%s）" % [id, str(Dimensions.current().get("name"))])
