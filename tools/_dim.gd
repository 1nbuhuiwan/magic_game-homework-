extends Node
## 临时自检：维度选择界面 + 分流（森林走选人、其余直接进游戏）。
const MENU := "res://scenes/ui/dimension_menu.tscn"
var frames := 0
var _menu: Node

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	_menu = load(MENU).instantiate()
	get_tree().root.add_child(_menu)
	get_tree().current_scene = _menu

func _check(label: String, ok: bool) -> void:
	print("TEST %s  %s" % ["PASS" if ok else "FAIL", label])

func _process(_d: float) -> void:
	frames += 1
	if frames == 20:
		get_viewport().get_texture().get_image().save_png("res://docs/dimension_menu.png")
		print("[截图] docs/dimension_menu.png")
	elif frames == 25:
		_check("一共 7 个维度（实际 %d）" % Dimensions.ALL.size(),
				Dimensions.ALL.size() == 7)
		_check("地下城维度已删除", Dimensions.find("dungeon").is_empty())
		_check("天空维度已删除", Dimensions.find("sky").is_empty())
		_check("圣殿锁着，选不进去", Dimensions.select("temple").is_empty())
		_check("森林只需选一个初始微精灵", Dimensions.select("forest") and
				Dimensions.needs_hero_pick())
		_check("沙漠不用选角色", Dimensions.select("desert") and
				not Dimensions.needs_hero_pick())
		var d := Dimensions.to_dict()
		Dimensions.current_id = "forest"
		Dimensions.from_dict(d)
		_check("存档往返记住维度（%s）" % Dimensions.current_id,
				Dimensions.current_id == "desert")
		print("[分流] 沙漠 → 直接进游戏")
		_menu._enter("desert")
	elif frames == 38:
		_check("沙漠进的是维度关卡（现在=%s）" % get_tree().current_scene.name,
				get_tree().current_scene.name == "DimensionLevel")
		_check("主角是骷髅人（实际 %s）" % str(Mage.primary.display_name),
				Mage.primary != null and Mage.primary.display_name == "骷髅人")
		var rig := get_tree().get_first_node_in_group("player").get_node("Rig")
		_check("角色分件换成了 skeleton（实际 %s）" % rig.actor_id(),
				rig.actor_id() == "skeleton")
		var props := get_tree().current_scene.get_node_or_null("Props")
		_check("边界撒了仙人掌（实际 %d 个）" % (props.get_child_count() if props else 0),
				props != null and props.get_child_count() == 34)
		_check("地面按维度染了色", _ground_tinted())
		_check("骷髅人的专属数值挂上了（hero=%s）" % HeroStats.hero_id,
				HeroStats.active() and HeroStats.hero_id == "skeleton")
		_check("专属数值是骨密度/骨龄/重生", HeroStats.stats.size() == 3
				and HeroStats.stats.has("bone_density"))
		# 法师那三条（温度/湿度/精神）在维度主角身上要关掉，
		# 左下角那排表盘换成主角自己的
		_check("维度里关掉了法师的生存数值", not Survival.active)
		var hud := get_tree().current_scene.get_node_or_null("HUD")
		_check("左下角换成主角的三条（法师那三条藏起来）",
				hud._hero_gauges.size() == 3 and hud._hero_gauges[0].visible
				and not hud._survival_gauges[0].visible)
		get_viewport().get_texture().get_image().save_png("user://_dim_desert.png")
		print("[截图] user://_dim_desert.png")
	elif frames == 44:
		get_tree().change_scene_to_file(MENU)
	elif frames == 50:
		_menu = get_tree().current_scene
		print("[分流] 森林 → 选人界面")
		_menu._enter("forest")
	elif frames == 62:
		_check("森林确实走到选人界面（现在=%s）" % get_tree().current_scene.name,
				get_tree().current_scene.name == "MainMenu")
	elif frames == 66:
		get_viewport().get_texture().get_image().save_png("user://_pick_hero.png")
		print("[截图] user://_pick_hero.png")
	elif frames == 70:
		get_tree().quit()

## 地面颜色是不是真的按维度换了（对比森林的白）。
func _ground_tinted() -> bool:
	var mesh := get_tree().current_scene.get_node_or_null("Ground/Mesh") as MeshInstance3D
	if mesh == null:
		return false
	var mat := mesh.material_override as StandardMaterial3D
	return mat != null and mat.albedo_color != Color.WHITE
