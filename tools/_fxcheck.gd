extends Node
## 临时：长时间模拟战斗，盯住斩击特效 —— 有没有不消失的、超大的、留在原地不走的。
const LEVEL := "res://scenes/world/dimension_level.tscn"
var frames := 0
var _player: Node3D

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
	if frames < 30:
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
		return
	# 每 3 秒把主角挪到别处：特效要是"留在原地不跟着走"，这里就会露出来
	if frames % 180 == 0:
		_player.global_position = Vector3(randf_range(-6.0, 6.0), 0.0,
				randf_range(-6.0, 6.0))
		print("—— 主角挪到 %s ——" % str(_player.global_position))
	# 每 2 秒贴脸放一只怪，逼出近战（自动砍 + 手动砍）
	if frames % 120 == 0:
		var enemy: Node3D = load("res://scenes/enemies/slime.tscn").instantiate()
		get_tree().current_scene.add_child(enemy)
		enemy.global_position = _player.global_position + Vector3(1.8, 0.0, 0.0)
		enemy.health = 400.0
	if frames % 30 == 0:
		_report()
	if frames > 1500:
		get_tree().quit()

func _report() -> void:
	var slashes := get_tree().get_nodes_in_group("fx_slash")
	var detail: Array[String] = []
	for n in slashes:
		var fx := n as MeshInstance3D
		detail.append("%.2f倍/%.1f米" % [fx.scale.x,
				fx.global_position.distance_to(_player.global_position)])
	# 全场景扫一遍：任何"活得比该活的久"的网格/精灵都揪出来
	# （主角自己的分件、边界摆件、地面、敌人不算）
	_scan(get_tree().current_scene)
	var leaked: Array[String] = []
	for id in _seen.keys():
		# 已经真的被释放了就把记录删掉，不然会一直误报
		if instance_from_id(id) == null:
			_seen.erase(id)
			continue
		var info: Dictionary = _seen[id]
		var age: int = frames - int(info["frame"])
		if age > 40:
			leaked.append("%s %s(%s) 活了%d帧 位置%s 缩放%.2f"
					% [str(info["path"]), str(info["name"]), str(info["class"]), age,
						str(info["at"]), float(info["scale"])])
			info["frame"] = frames          # 只报一次
	print("第%4d帧 斩击=%d %s  ｜ 活太久的节点=%d %s"
			% [frames, slashes.size(), " ".join(detail), leaked.size(),
				" ;; ".join(leaked)])

var _seen: Dictionary = {}

func _scan(node: Node) -> void:
	for c in node.get_children():
		var path := str(c.get_path())
		var skip := path.contains("Player") or path.contains("Props") \
				or path.contains("Ground") or path.contains("Enemies") \
				or path.contains("HUD") or path.contains("Camera")
		if not skip and (c is MeshInstance3D or c is Sprite3D):
			var id := c.get_instance_id()
			if not _seen.has(id):
				var at := Vector3.ZERO
				var sc := 1.0
				if c is Node3D:
					at = (c as Node3D).global_position
					sc = (c as Node3D).scale.x
				_seen[id] = {"frame": frames, "name": c.name, "class": c.get_class(),
						"path": path, "at": at, "scale": sc}
		_scan(c)
