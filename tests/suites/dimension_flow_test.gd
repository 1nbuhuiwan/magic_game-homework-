extends Node
## 测试：维度选择界面 + 分流（森林走选微精灵、其余直接进游戏）。
const MENU := "res://scenes/ui/dimension_menu.tscn"
const Shot := preload("res://tests/support/screenshot.gd")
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
		Shot.shot(self, "user://test_dimension_menu.png")
		print("[截图] docs/dimension_menu.png")
	elif frames == 22:
		# 维度卡：两行字各自独立居中、都在卡里（2026-11-25 用户报“种族行偏左”）
		var cards := _find_buttons(_menu)
		var has_save := SaveSystem.has_save()
		_check("维度卡 %d 张（%s）" % [7 + (1 if has_save else 0), "含继续游戏" if has_save else "无存档"],
				cards.size() == 7 + (1 if has_save else 0))
		if not cards.is_empty():
			var card: Button = cards[0]
			var labels: Array = []
			for c in card.get_children():
				if c is Label:
					labels.append(c)
			_check("卡片里有名字 + 种族两个 Label（实际 %d）" % labels.size(), labels.size() == 2)
			if labels.size() == 2:
				for l in labels:
					var center_dx: float = absf((l.global_position.x + l.size.x * 0.5)
							- (card.global_position.x + card.size.x * 0.5))
					_check("「%s」水平居中（偏 %.2f px）" % [l.text, center_dx], center_dx <= 1.0)
					_check("「%s」在卡内" % l.text,
							l.global_position.y >= card.global_position.y
							and l.global_position.y + l.size.y <= card.global_position.y + card.size.y)
			var sb := card.get_theme_stylebox("normal") as StyleBoxTexture
			_check("卡片底用整块面板（不是 buttons/ 拟物图）",
					sb != null and sb.texture != null and sb.texture.resource_path.contains("panel_small"))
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
		_check("沙漠进的是沙漠关卡（现在=%s）" % get_tree().current_scene.name,
				get_tree().current_scene.name == "DesertLevel")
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
		# 审查 S5：CLEARED 存档读回后必须把圣殿门补回来，否则是空场软锁
		var lvl: Node = get_tree().current_scene.get_node_or_null("Level")
		if lvl != null and lvl.has_method("from_dict"):
			lvl.from_dict({"phase": 2, "time_left": 0.0, "difficulty": 1.0})
			_check("CLEARED 存档读回后补刷了圣殿门",
					get_tree().current_scene.find_child("TempleGate", true, false) != null)
		Shot.shot(self, "user://test_dim_desert.png")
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
		# 2026-12-23：通关任意一个维度后，维度界面的圣殿卡解锁，点进去直接是 temple.tscn，
		# 并且带的是已通关维度里排最后的那位主角（这里清了沙漠 → 骷髅人）。
		TempleProgress.reset()
		TempleProgress.mark_cleared("desert")
		get_tree().change_scene_to_file(MENU)
	elif frames == 70:
		_menu = get_tree().current_scene
		var temple_card: Button = null
		var all_cards := _find_buttons(_menu)
		for c in all_cards:
			for ch in c.get_children():
				if ch is Label and ch.text == "圣殿":
					temple_card = c
		_check("维度界面里找得到圣殿卡", temple_card != null)
		_check("通关 1 个维度后圣殿卡可点（disabled=%s）" % (str(temple_card.disabled) if temple_card != null else "无"),
				temple_card != null and not temple_card.disabled)
		_check("通关后 Dimensions.select(\"temple\") 选得进去", not Dimensions.select("temple").is_empty())
		if temple_card != null and not temple_card.disabled:
			_menu._enter("temple")
	elif frames == 82:
		var cs: Node = get_tree().current_scene
		var path: String = str(cs.scene_file_path) if cs != null else ""
		_check("维度界面点圣殿进了 temple.tscn（当前 %s）" % path, path.ends_with("temple.tscn"))
		_check("进圣殿带的是最近通关维度的主角：骷髅人（hero=%s）" % HeroStats.hero_id,
				HeroStats.hero_id == "skeleton" and Mage.primary != null and Mage.primary.rig_sprite == "skeleton")
		_check("进圣殿记得来源 = desert（%s）" % TempleProgress.source_dimension,
				TempleProgress.source_dimension == "desert" and TempleProgress.in_temple)
		get_tree().quit()

## 地面颜色是不是真的按维度换了（对比森林的白）。
func _ground_tinted() -> bool:
	var mesh := get_tree().current_scene.get_node_or_null("Ground/Mesh") as MeshInstance3D
	if mesh == null:
		return false
	var mat := mesh.material_override as StandardMaterial3D
	return mat != null and mat.albedo_color != Color.WHITE


## 把界面里的按钮按树序收出来（维度卡就是 GridContainer 里的 Button）。
func _find_buttons(n: Node, out: Array = []) -> Array:
	for c in n.get_children():
		if c is Button:
			out.append(c)
		_find_buttons(c, out)
	return out
