extends CanvasLayer
## 抬头显示。整套界面在代码里搭 —— 布局改动频繁，写场景文件反而更难维护。
##
## 左上显示生命与法力，左下保留三表盘，技能栏位于底部中央。
const UI_DIR := "res://assets/sprites/ui"
const SKILL_KEYS := ["N", "M", "I", "O"]
const ART := "res://assets/ui/astrolabe/"
const GAUGE_Y := 748.0
const GAUGE_STEP := 124.0
const BOOK_STEP := 48.0
const MINIMAP_SIZE := 168.0
## 小地图相机的正交视野（世界单位）。关卡更小时会按地图尺寸收窄。
const MINIMAP_VIEW := 92.0

## 缺氧时的屏幕扭曲层（只有海洋主角用得上）。
var _dizzy: DizzyOverlay = null
var _root: Control
var _toast: Label
var _prompt: Label
var _status_line: Label
var _level_banner: Label
var _boss_panel: Control
var _boss_bar: UIBar
var _hp: UIBar
var _mp: UIBar
var _portrait: TextureRect
var _level_tag: Label
var _skill_timers: Array[Label] = []
var _banner_frame: TextureRect
var _xp_fill: TextureProgressBar
var _xp_levelup: TextureRect
var _xp_flash_left: float = 0.0
var _last_skill_path := ""
var _skill_icons: Array[TextureRect] = []
var _skill_tags: Array[Label] = []
var _book_icons: Array[TextureRect] = []
var _book_name: Label
var _selected: TextureRect
var _book_holder: Control
var _minimap_rect: TextureRect
var _minimap_frame: Control
var _minimap_dot: TextureRect
var _minimap_cam: Camera3D
var _screen_tint: ColorRect
## 左下角那排表盘：法师跑温度/湿度/精神，维度主角跑自己的三条。
## 两套**同一个位置**，按 HeroStats 有没有内容互相顶替。
var _survival_gauges: Array[Control] = []
var _hero_gauges: Array[Control] = []
## 这排主角表盘是照哪个主角建的。主角换了就重建（正常流程里进维度时已经建好了）。
var _hero_gauges_for: String = ""

var _toast_tween: Tween = null
var _level: Node = null
var _boss: Node = null
var _boss_name: Label = null
var _tween: Tween = null


func _ready() -> void:
	EventBus.player_health_changed.connect(_on_health_changed)
	EventBus.player_mana_changed.connect(_on_mana_changed)
	EventBus.player_xp_changed.connect(_on_xp_changed)
	EventBus.player_leveled_up.connect(_on_leveled_up)
	EventBus.interact_target_changed.connect(_on_interact_target_changed)
	Mage.loadout_changed.connect(_on_portrait_changed)
	Mage.active_changed.connect(_on_portrait_changed)
	EventBus.micro_spirit_acquired.connect(_on_micro_spirit_acquired)
	EventBus.temple_reached.connect(_on_temple_reached)
	EventBus.guardian_reached.connect(_on_guardian_reached)
	EventBus.hidden_cache_found.connect(_on_hidden_cache_found)
	SaveSystem.game_saved.connect(_on_game_saved)
	SaveSystem.game_loaded.connect(_on_game_loaded)
	SaveSystem.load_failed.connect(_on_load_failed)
	EventBus.checkpoint_saved.connect(_on_checkpoint_saved)
	SpellBook.changed.connect(_refresh_books)

	_root = Control.new()
	_root.anchor_right = 1.0
	_root.anchor_bottom = 1.0
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_build_tint()
	_build_bottom_left()
	_build_skills()
	_build_books()
	_build_minimap()
	_build_banners()
	# 缺氧眩晕的全屏扭曲（shader 在 scripts/ui/dizzy_overlay.gd 里建）
	_dizzy = DizzyOverlay.new()
	add_child(_dizzy)

	_refresh_books()
	_sync_from_state()


func _process(delta: float) -> void:
	_update_screen_tint()
	_update_status_line()
	_update_level_banner()
	_banner_frame.visible = not _level_banner.text.is_empty()
	_update_skills()
	_update_minimap()
	_sync_gauge_mode()
	_update_dizzy()
	if _xp_flash_left > 0.0:
		_xp_flash_left = maxf(0.0, _xp_flash_left - delta)
		if _xp_levelup != null:
			_xp_levelup.visible = _xp_flash_left > 0.0
			_xp_levelup.modulate.a = clampf(_xp_flash_left / 0.6, 0.0, 1.0)


## 左下角那排表盘显示谁：法师那三条（温度/湿度/精神），还是维度主角的专属数值。
func _sync_gauge_mode() -> void:
	if _survival_gauges.is_empty() and _hero_gauges.is_empty() \
			and HeroStats.hero_id == _hero_gauges_for:
		return
	if HeroStats.hero_id != _hero_gauges_for:
		_rebuild_hero_gauges()
	var hero := HeroStats.active()
	for g in _survival_gauges:
		g.visible = not hero
	for g in _hero_gauges:
		g.visible = hero


# ── 搭建 ───────────────────────────────────────────────────────────────


func _build_tint() -> void:
	_screen_tint = ColorRect.new()
	_screen_tint.anchor_right = 1.0
	_screen_tint.anchor_bottom = 1.0
	_screen_tint.color = Color(1, 1, 1, 0)
	_screen_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_screen_tint)


## 左下三表盘，状态提示单独排在上方。
func _build_bottom_left() -> void:
	_status_line = _label(Vector2(26, GAUGE_Y - 58), Vector2(470, 54), 16,
			Color(1.0, 0.86, 0.5), HORIZONTAL_ALIGNMENT_LEFT)

	_status_line.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_status_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in 3:
		var gauge: Control = load("res://scenes/ui/stat_gauge.tscn").instantiate()
		gauge.stat_id = ["temperature", "humidity", "sanity"][i]
		gauge.title = ["温度", "湿度", "精神"][i]
		gauge.name = "Dial_" + gauge.stat_id
		gauge.position = Vector2(22 + i * GAUGE_STEP, GAUGE_Y)
		_root.add_child(gauge)
		_survival_gauges.append(gauge)
	# 头像框/经验环/头像/血条只建一次；换主角时只重建那三个表盘。
	_build_portrait_block()
	# 维度主角的专属数值占**同一个位置**：有专属数值就顶掉法师那三条。
	_rebuild_hero_gauges()
	_sync_gauge_mode()


func _rebuild_hero_gauges() -> void:
	for g in _hero_gauges:
		g.queue_free()
	_hero_gauges.clear()
	_hero_gauges_for = HeroStats.hero_id
	var i := 0
	for id in HeroStats.defs:
		var gauge: Control = load("res://scenes/ui/hero_gauge.tscn").instantiate()
		gauge.stat_id = str(id)
		gauge.title = str(HeroStats.defs[id]["label"])
		gauge.name = "Dial_" + gauge.stat_id
		gauge.position = Vector2(22 + i * GAUGE_STEP, GAUGE_Y)
		gauge.visible = false
		_root.add_child(gauge)
		_hero_gauges.append(gauge)
		i += 1


func _art(id: String, pos: Vector2, parent: Control) -> TextureRect:
	var art := TextureRect.new()
	art.texture = load(ART + id + ".png")
	art.position = pos
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	return art


func _build_portrait_block() -> void:
	_hp = _bar(Vector2(108, 37), Vector2(256, 28), "hp")
	_mp = _bar(Vector2(108, 69), Vector2(256, 28), "mp")
	_hp.name = "Health"
	_mp.name = "Mana"
	var frame := _art("portrait", Vector2(20, 18), _root)
	_xp_fill = TextureProgressBar.new()
	_xp_fill.texture_progress = preload("res://assets/ui/astrolabe/xp.png")
	_xp_fill.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	_xp_fill.name = "Experience"
	_xp_fill.step = 0
	_xp_fill.size = Vector2(104, 104)
	_xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_xp_fill)
	_xp_levelup = _art("levelup", Vector2.ZERO, frame)
	_xp_levelup.visible = false
	_portrait = TextureRect.new()
	_portrait.position = Vector2(18, 18)
	_portrait.size = Vector2(68, 68)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_portrait)
	_refresh_portrait()
	_art("level", Vector2(42, 104), _root)
	_level_tag = _label(Vector2(42, 104), Vector2(60, 24), 14, Color("#ffe198"), HORIZONTAL_ALIGNMENT_CENTER)


## 技能图标与冷却共用中心，按键始终留在底部铭牌。
func _build_skills() -> void:
	for i in 4:
		var pos := Vector2(649 + i * 78, 794)
		var pad := _art("slot", pos, _root)
		var icon := TextureRect.new()
		icon.position = Vector2(10, 8)
		icon.size = Vector2(48, 48)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if i < 3:
			icon.texture = load(ART + "skill_%s.png" % SKILL_KEYS[i].to_lower())
		pad.add_child(icon)
		_skill_icons.append(icon)
		var tag := _label(pos + Vector2(0, 56), Vector2(68, 26), 16, Color("#ffe7a5"), HORIZONTAL_ALIGNMENT_CENTER)
		tag.name = "Key%d" % i
		_skill_tags.append(tag)
		var timer := _label(pos, Vector2(68, 64), 25, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		timer.name = "Cooldown%d" % i
		_skill_timers.append(timer)


## 右下六个固定书位，切换时移动选中框，空装备栏整体隐藏。
func _build_books() -> void:
	_book_holder = Control.new()
	_book_holder.name = "Books"
	_book_holder.position = Vector2(1268, 782)
	_book_holder.size = Vector2(308, 94)
	_book_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_book_holder)
	_art("books", Vector2(0, 32), _book_holder)
	_selected = _art("selected", Vector2(8, 32), _book_holder)
	_book_name = _label(Vector2.ZERO, Vector2(308, 30), 18, Color("#ffde96"), HORIZONTAL_ALIGNMENT_CENTER)
	_book_name.name = "Current"
	_book_name.reparent(_book_holder, false)
	for i in SpellBook.MAX_EQUIP:
		var icon := TextureRect.new()
		icon.size = Vector2(44, 44)
		icon.position = Vector2(12 + i * BOOK_STEP, 41)
		icon.pivot_offset = Vector2(22, 22)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_book_holder.add_child(icon)
		_book_icons.append(icon)


## 右上：小地图。一个俯视的正交相机渲染到 SubViewport，再贴到角上。
func _build_minimap() -> void:
	var frame := Control.new()
	frame.anchor_left = 1.0
	frame.anchor_right = 1.0
	frame.offset_left = -MINIMAP_SIZE - 22.0
	frame.offset_right = -22.0
	frame.offset_top = 22.0
	frame.offset_bottom = MINIMAP_SIZE + 22.0
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(frame)
	_minimap_frame = frame

	var vp := SubViewport.new()
	vp.size = Vector2i(int(MINIMAP_SIZE) - 8, int(MINIMAP_SIZE) - 8)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.disable_3d = false
	add_child(vp)
	_minimap_cam = Camera3D.new()
	_minimap_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_minimap_cam.size = MINIMAP_VIEW
	_minimap_cam.rotation_degrees = Vector3(-90, 0, 0)
	_minimap_cam.position = Vector3(0, 40, 0)
	_minimap_cam.far = 120.0
	vp.add_child(_minimap_cam)

	_minimap_rect = TextureRect.new()
	_minimap_rect.position = Vector2.ZERO
	_minimap_rect.size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	_minimap_rect.texture = vp.get_texture()
	_minimap_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_minimap_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_minimap_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_minimap_rect)
	_art("map", Vector2(-10, -10), frame)
	_minimap_dot = _art("marker", Vector2.ZERO, frame)


## 顶部横幅、BOSS 血条、提示、飘字
func _build_banners() -> void:
	# 基准分辨率固定 1600x900（canvas_items 拉伸），所以这里直接把坐标写死，
	# 不用锚点 —— 先给 position 再改 anchor_right 会把矩形拉成两倍宽，文字直接飞出屏幕。
	_banner_frame = _art("banner", Vector2(630, 13), _root)
	_level_banner = _label(Vector2(0, 18), Vector2(1600, 44), 22,
			Color(1.0, 0.94, 0.75), HORIZONTAL_ALIGNMENT_CENTER)

	_boss_panel = Control.new()
	_boss_panel.anchor_left = 0.5
	_boss_panel.anchor_right = 0.5
	_boss_panel.offset_left = -260.0
	_boss_panel.offset_right = 260.0
	_boss_panel.offset_top = 64.0
	_boss_panel.offset_bottom = 116.0
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_boss_panel)
	var nm := _label(Vector2(0, 0), Vector2(520, 30), 22,
			Color(1.0, 0.82, 0.72), HORIZONTAL_ALIGNMENT_CENTER)
	_boss_name = nm
	nm.text = "森林巨熊"
	nm.reparent(_boss_panel)
	# reparent 默认保持世界变换：名字本来建在 (0,0)，会被倒推成 (-540,-64)，
	# 于是飘到屏幕左上角，和居中的血条错开。这里按面板内坐标重新归位。
	nm.position = Vector2.ZERO
	_boss_bar = _bar(Vector2.ZERO, Vector2(520, 18), "boss")
	_boss_bar.reparent(_boss_panel)
	_boss_bar.position = Vector2(0, 34)
	_set_boss_bar(false)

	_prompt = _label(Vector2(0, 0), Vector2(1600, 30), 18,
			Color(0.96, 0.94, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_prompt.position = Vector2(0, 746)
	_prompt.size = Vector2(1600, 30)
	_toast = _label(Vector2(0, 0), Vector2(1600, 30), 22,
			Color(1.0, 0.96, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	_toast.position = Vector2(0, 708)
	_toast.size = Vector2(1600, 30)


# ── 小工具 ─────────────────────────────────────────────────────────────


func _label(pos: Vector2, box: Vector2, font_size: int, color: Color,
		align: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = box
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.1))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(l)
	return l


func _bar(pos: Vector2, box: Vector2, kind: String) -> UIBar:
	var bar := UIBar.new()
	bar.setup(kind, box)
	bar.position = pos
	bar.max_value = 100.0
	bar.value = 100.0
	_root.add_child(bar)
	return bar


func _draw_xp_ring() -> void:
	if _xp_fill == null:
		return
	var ratio := clampf(GameState.xp / maxf(GameState.xp_to_next, 0.001), 0.0, 1.0)
	_xp_fill.value = ratio * 100.0
	_level_tag.text = "Lv.%d" % GameState.level


# ── 魔法书转盘 ─────────────────────────────────────────────────────────


## 重排六本书。`animate` = 转动一格时带过渡。
func _refresh_books() -> void:
	if _book_holder == null:
		return
	var animate := _selected.visible and _book_holder.visible
	_book_holder.visible = SpellBook.equipped.any(func(id: String) -> bool: return not id.is_empty())
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var current := SpellBook.active_id()
	_book_name.text = str(SpellBook.books[current]["name"]) if current != "" else ""
	_selected.visible = current != ""
	var target := Vector2(8 + SpellBook.active_slot * BOOK_STEP, 32)
	if animate and _selected.position != target:
		_tween = create_tween()
		_tween.tween_property(_selected, "position", target, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_selected.position = target
	for i in SpellBook.MAX_EQUIP:
		var id: String = SpellBook.equipped[i]
		var icon := _book_icons[i]
		icon.visible = not id.is_empty()
		if icon.visible:
			var active := i == SpellBook.active_slot
			icon.texture = load(_icon_path(id, active))
			icon.scale = Vector2.ONE if active else Vector2(0.8, 0.8)
			icon.modulate = Color.WHITE if active else Color(0.75, 0.75, 0.86)


## 出战格里可能是魔法书，也可能是普通卷轴 —— 图标各在各的目录，
## 而且只有魔法书有"摊开"那张（books/open/）。
func _icon_path(id: String, active: bool) -> String:
	if SpellBook.is_scroll(id):
		return "res://assets/ui/icons/scroll/scroll_%s.png" % ("blessed" if SpellBook.is_blessed(id) else "normal")
	var cover := "%s/books/%s%s.png" % [UI_DIR, "open/" if active else "", id]
	if ResourceLoader.exists(cover):
		return cover
	return "res://assets/ui/icons/book/book_%s.png" % ("open" if active else "closed")


# ── 每帧刷新 ───────────────────────────────────────────────────────────


func _is_new_forest() -> bool:
	var level := get_tree().get_first_node_in_group("level")
	return level != null and level.has_method("is_new_forest") and level.is_new_forest()


## 森林来源的操作（含从森林进圣殿）：K 普攻 / J 元素，第四格不显示 E 书。
func _is_forest_controls() -> bool:
	if Dimensions.current_id == "forest" and not HeroStats.active():
		return true
	return TempleProgress.in_temple and TempleProgress.source_dimension == "forest"


func _update_fourth_icon(path: String) -> void:
	if _last_skill_path != path:
		_last_skill_path = path
		# 新图标走运行时 load：美术尚未导入时不报错，也不影响其他 HUD。
		_skill_icons[3].texture = load(path) if path != "" and ResourceLoader.exists(path) else null


func _update_skills() -> void:
	var ids := [Skills.PRIEST, Skills.WARRIOR, Skills.HERO, Skills.MAGE]
	var forest := _is_forest_controls()
	for i in ids.size():
		var id: String = ids[i]
		var cd := Skills.cooldown_left(id)
		var key: String = SKILL_KEYS[i]
		if forest and i == 3:
			# 森林新版：第四格是 J 元素攻击；E 魔法书暂不绑键。
			var palette := Elements.palette_name(Mage.active_element())
			_update_fourth_icon(ART + "skill_%s.png" % palette)
			_skill_tags[3].text = "J"
			_skill_timers[3].text = ""
			_skill_icons[3].modulate = Color(1, 1, 1, 1)
			continue
		if i == 3:
			if HeroStats.has_ultimate():
				# 2026-12-23：有大招的主角的第 4 格是 O 大招（图标 / 冷却都读 HeroStats）
				_update_fourth_icon(ART + "skill_o_%s.png" % HeroStats.hero_id)
				cd = HeroStats.ultimate_cooldown_left()
			else:
				# O 放出战格的魔法书；那一格要是装的是普通卷轴，就改成 K 手动放。
				var aid := SpellBook.active_id()
				_update_fourth_icon(_icon_path(aid, false) if aid != "" else "")
				if SpellBook.is_scroll(aid):
					key = "K"
					cd = 0.0
				else:
					cd = float(SpellBook.cooldowns.get(aid, 0.0))
		_skill_tags[i].text = key
		_skill_timers[i].text = str(ceili(cd)) if cd > 0.05 else ""
		if Skills.is_active(id):
			_skill_icons[i].modulate = Color(1.35, 1.28, 0.92)
		elif cd > 0.05:
			_skill_icons[i].modulate = Color(0.42, 0.42, 0.55)
		else:
			_skill_icons[i].modulate = Color(1, 1, 1, 1)


func _update_level_banner() -> void:
	if _level == null or not is_instance_valid(_level):
		_level = get_tree().get_first_node_in_group("level")
		if _level == null:
			_level_banner.text = ""
			_set_boss_bar(false)
			return
	if TempleProgress.in_temple:
		_level_banner.text = "圣殿"
		_level_banner.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55))
		_update_boss_bar()
		return
	if _is_new_forest():
		# 护法战：顶上换名字 + 血条（护法挂在 boss 组里，_update_boss_bar 自己会找）
		var g: Node = _level.current_guardian() if _level.has_method("current_guardian") else null
		if g != null and is_instance_valid(g):
			_level_banner.text = "护法 · %s" % str(g.get("display_name"))
			_level_banner.add_theme_color_override("font_color", Color(1.0, 0.80, 0.45))
			_boss = g
			_update_boss_bar()
		else:
			_level_banner.text = "森林 · 探索"
			_level_banner.add_theme_color_override("font_color", Color(0.78, 0.95, 0.75))
			_set_boss_bar(false)
		return
	if _level.has_method("current_elite"):
		_update_desert_banner()
		return
	if _level.has_method("progress_text") and _level.phase == 0:
		# 海洋：横向三段推进，横幅显示"第几段 + 当前赛道 + 还剩几只"
		_level_banner.text = str(_level.progress_text())
		_level_banner.add_theme_color_override("font_color", Color(0.62, 0.86, 1.0))
		_set_boss_bar(false)
		return
	if _level.phase == 1:                      # BOSS
		_level_banner.text = "BOSS"
		_level_banner.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45))
		_update_boss_bar()
	elif _level.phase == 2:                    # CLEARED
		# 森林之外没有"第一关"这回事，报维度名
		_level_banner.text = ("第一关 · 通关" if Dimensions.current_id == "forest"
				else "%s · 清空" % str(Dimensions.current().get("name", "维度")))
		_level_banner.add_theme_color_override("font_color", Color(0.65, 1.0, 0.7))
		_set_boss_bar(false)
	elif _level.phase == 3:                    # MYSTERY
		_level_banner.text = "？？？"
		_level_banner.add_theme_color_override("font_color", Color(0.78, 0.62, 1.0))
		_set_boss_bar(false)
	else:
		var t: float = _level.time_left
		var head := "" if Dimensions.current_id == "forest" \
				else "%s · " % str(Dimensions.current().get("name", ""))
		_level_banner.text = "%s存活 %d:%02d" % [head, int(t) / 60, int(t) % 60]
		_level_banner.add_theme_color_override("font_color", Color(1.0, 0.94, 0.75))
		_set_boss_bar(false)


## 沙漠：有活着的精英就先报「精英 · 名字」+ 血条；BOSS 阶段报 BOSS；其余走通用文案。
func _update_desert_banner() -> void:
	var e: Node = _level.current_elite() if _level.has_method("current_elite") else null
	if e != null and is_instance_valid(e):
		_level_banner.text = "精英 · %s" % str(e.get("display_name"))
		_level_banner.add_theme_color_override("font_color", Color(1.0, 0.78, 0.42))
		_boss = e
		_update_boss_bar()
		return
	var b: Node = _level.current_boss() if _level.has_method("current_boss") else null
	if b != null and is_instance_valid(b):
		_level_banner.text = "BOSS · %s" % str(b.get("display_name"))
		_level_banner.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45))
		_boss = b
		_update_boss_bar()
		return
	_boss = null
	_set_boss_bar(false)
	if _level.phase == 2:
		_level_banner.text = "%s · 清空" % str(Dimensions.current().get("name", "维度"))
		_level_banner.add_theme_color_override("font_color", Color(0.65, 1.0, 0.7))
	else:
		var t: float = _level.time_left
		_level_banner.text = "%s · 存活 %d:%02d" % [
				str(Dimensions.current().get("name", "")), int(t) / 60, int(t) % 60]
		_level_banner.add_theme_color_override("font_color", Color(1.0, 0.94, 0.75))


func _set_boss_bar(show_it: bool) -> void:
	if _boss_panel != null:
		_boss_panel.visible = show_it


func _update_boss_bar() -> void:
	if _boss == null or not is_instance_valid(_boss):
		_boss = get_tree().get_first_node_in_group("boss")
	if _boss == null or not is_instance_valid(_boss):
		_set_boss_bar(false)
		return
	_set_boss_bar(true)
	if _boss_name != null:
		_boss_name.text = _boss_title(_boss)
	var mx: float = maxf(1.0, _boss.max_health)
	_boss_bar.max_value = mx
	_boss_bar.value = _boss.health


## 小地图相机跟主角，但夹在地图边界内；玩家点按相对位置偏移。
## 边界由关卡自己的 `minimap_bounds()` 声明（世界坐标）。
## ⚠️ 那个矩形要和地形**真的重合**（森林是以原点为中心的 200×96）：
## 声明错了相机会被夹到地图外，小地图就会一半是黑的（2026-11-25 报的就是这个）。
func _update_minimap() -> void:
	if _minimap_cam == null or not is_instance_valid(_minimap_cam):
		return
	# 侧视海洋关卡声明 show_minimap() = false：那个朝下的正交相机在这里没有意义，整个藏起来
	var show_it := true
	if _level != null and _level.has_method("show_minimap"):
		show_it = bool(_level.show_minimap())
	if _minimap_frame != null:
		_minimap_frame.visible = show_it
	if not show_it:
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	# 空矩形 = 关卡没声明，直接跟着主角，不夹。
	var bounds := Rect2()
	if _level != null and _level.has_method("minimap_bounds"):
		bounds = _level.minimap_bounds()
	if bounds.size != Vector2.ZERO:
		# 关卡比默认视野小就把视野收一收（留 24 单位给边缘摆件），别让小地图大半是空地
		_minimap_cam.size = clampf(maxf(bounds.size.x, bounds.size.y) + 24.0, 40.0, MINIMAP_VIEW)
	var half := _minimap_cam.size * 0.5
	var cam_x := p.global_position.x
	var cam_z := p.global_position.z
	if bounds.size.x > _minimap_cam.size:
		cam_x = clampf(cam_x, bounds.position.x + half, bounds.end.x - half)
	elif bounds.size.x > 0.0:
		cam_x = bounds.get_center().x
	if bounds.size.y > _minimap_cam.size:
		cam_z = clampf(cam_z, bounds.position.y + half, bounds.end.y - half)
	elif bounds.size.y > 0.0:
		cam_z = bounds.get_center().y
	_minimap_cam.global_position = Vector3(cam_x, 40, cam_z)
	if _minimap_dot != null:
		var inner := MINIMAP_SIZE
		var scale := inner / _minimap_cam.size
		_minimap_dot.position = Vector2(
				MINIMAP_SIZE * 0.5 + (p.global_position.x - cam_x) * scale - 8.0,
				MINIMAP_SIZE * 0.5 + (p.global_position.z - cam_z) * scale - 8.0)


## 出界时整屏染色。三条数值里最严重的那个决定颜色。
func _update_screen_tint() -> void:
	var tint := Color(1, 1, 1, 0)
	var heat := PlayerEffects.severity(Survival.TEMPERATURE, true)
	var chill := PlayerEffects.severity(Survival.TEMPERATURE, false)
	var wet := PlayerEffects.severity(Survival.HUMIDITY, true)
	var dry := PlayerEffects.severity(Survival.HUMIDITY, false)
	var collapse := PlayerEffects.severity(Survival.SANITY, false)
	var frenzy := PlayerEffects.severity(Survival.SANITY, true)
	var worst := maxf(maxf(heat, chill), maxf(maxf(wet, dry), maxf(collapse, frenzy)))
	if worst > 0.0:
		var c := Color(1, 1, 1)
		if heat >= worst:
			c = Color(1.0, 0.45, 0.3)
		elif chill >= worst:
			c = Color(0.45, 0.7, 1.0)
		elif wet >= worst:
			c = Color(0.4, 0.6, 1.0)
		elif dry >= worst:
			c = Color(1.0, 0.85, 0.5)
		elif collapse >= worst:
			c = Color(0.6, 0.45, 0.9)
		else:
			c = Color(1.0, 0.8, 0.4)
		tint = Color(c.r, c.g, c.b, worst * 0.15)
	_screen_tint.color = tint


## 状态那一行（骨骼/凡人/Q 冷却/操作提示）。
func _update_status_line() -> void:
	var parts: Array[String] = []
	for row in Statuses.active_report():
		parts.append("%s %.1fs" % [row["name"], row["remaining"]])
	var affinity := PlayerEffects.ice_affinity()
	if affinity > 0.0:
		parts.append("冰系亲和 +%d%%" % roundi(
				affinity * PlayerEffects.ICE_AFFINITY_MAX_BONUS * 100.0))
	# 维度主角那套自己的状态（骨折 / 凡人）也报在这一行
	if HeroStats.active():
		var hero_line := HeroStats.status_text()
		if hero_line != "":
			parts.append(hero_line)
		if HeroStats.has_skill():
			var cd := HeroStats.skill_cooldown_left()
			var sk := HeroStats.skill_name()
			parts.append("Q %s：就绪" % sk if cd <= 0.0 else "Q %s：%.1fs" % [sk, cd])
	# 火 / 冰没有专属数值（active=false），但 O 大招的名称与冷却一样要提示。
	if HeroStats.has_ultimate():
		var ucd := HeroStats.ultimate_cooldown_left()
		var uname := HeroStats.ultimate_name()
		parts.append("O %s：就绪" % uname if ucd <= 0.0 else "O %s：%.1fs" % [uname, ucd])
	if HeroStats.has_melee():
		parts.append("K 骨刀 · J 骨刺")
	elif HeroStats.hero_id in ["shark", "mud"]:
		parts.append("J %s（手动）" % _manual_spell_name())
	elif _is_forest_controls():
		parts.append("K 普攻 · J 元素")
	elif HeroStats.hero_id in ["flame", "frost"]:
		parts.append("J %s（手动）" % _manual_spell_name())
	_status_line.text = "　".join(parts)


func _manual_spell_name() -> String:
	var spell := Mage.active_spell()
	return spell.display_name if spell != null else "攻击"


# ── 信号 ───────────────────────────────────────────────────────────────


func _on_health_changed(current: float, maximum: float) -> void:
	_hp.max_value = maximum
	_hp.value = current


func _on_mana_changed(current: float, maximum: float) -> void:
	_mp.max_value = maximum
	_mp.value = current


func _on_xp_changed(current: float, maximum: float) -> void:
	_draw_xp_ring()


func _on_leveled_up(level: int) -> void:
	_xp_flash_left = 0.6
	if _xp_levelup != null:
		_xp_levelup.visible = true
		_xp_levelup.modulate.a = 1.0
	var before := _pellet_count(level - 1)
	var now := _pellet_count(level)
	if now > before:
		# 这一级刚好把扇形接成一整圈的话，值得单独喊一声。
		if before < Progression.RING_FULL_PELLETS and now >= Progression.RING_FULL_PELLETS:
			_show_toast("升级！ Lv.%d　弹幕 +%d（%d 发）—— 接成一整圈了！"
					% [level, now - before, now])
		else:
			_show_toast("升级！ Lv.%d　弹幕 +%d（共 %d 发）" % [level, now - before, now])
	else:
		_show_toast("升级！ Lv.%d" % level)


## 当前出战法术一次打几发。
func _pellet_count(level: int) -> int:
	var spell := Mage.active_spell()
	var nb := spell.projectile_count if spell != null else 1
	return Progression.projectile_count(nb, level)


func _on_micro_spirit_acquired(name: String) -> void:
	_show_toast("获得 %s 的加护" % name)


func _on_temple_reached() -> void:
	_show_toast("进入圣殿：已通关 %d 个维度" % TempleProgress.cleared_count())


func _on_guardian_reached(name: String) -> void:
	_show_toast("护法现身：%s" % name)


func _on_hidden_cache_found(name: String) -> void:
	_show_toast("发现 %s" % name)


func _on_interact_target_changed(target: Node3D) -> void:
	if target == null or not is_instance_valid(target):
		_prompt.text = ""
		return
	var label := "交互"
	if target.has_method("get_prompt"):
		label = str(target.get_prompt())
	_prompt.text = "[F] %s" % label


func _on_game_saved() -> void:
	_show_toast("已存档")


func _on_checkpoint_saved() -> void:
	_show_toast("存档点 · Lv.%d 已记录" % GameState.level)


func _on_game_loaded() -> void:
	_show_toast("已读档")
	_sync_from_state()


func _on_load_failed(reason: String) -> void:
	_show_toast("读档失败：%s" % reason)


func _show_toast(message: String) -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast.text = message
	_toast.modulate = Color(1, 1, 1, 1)
	_toast_tween = create_tween()
	_toast_tween.tween_interval(0.9)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)


func _sync_from_state() -> void:
	_on_health_changed(GameState.health, GameState.max_health)
	_on_mana_changed(GameState.mana, GameState.max_mana)
	_on_xp_changed(GameState.xp, GameState.xp_to_next)
	_refresh_books()



## 缺氧眩晕：把 HeroStats 的严重度喂给扭曲层。
func _update_dizzy() -> void:
	if _dizzy != null:
		_dizzy.amount = HeroStats.dizzy_amount()


## BOSS 血条上方的名字：护法用自己的 display_name，旧竞技场巨熊保留原名。
func _boss_title(boss: Node) -> String:
	var dn: Variant = boss.get("display_name")
	if dn != null and str(dn) != "":
		return str(dn)
	if str(boss.get("monster_id")) == "boss_bear":
		return "森林巨熊"
	return "BOSS"


## 左下角头像 = 当前出战微精灵的属性立绘（火/冰/风/秘法四张）。
## 2026-12-05 用户报"微精灵图标被盖住"：其实是从 c263771 起就没人再给它赋贴图了，
## 剩下空框 + 经验环的深色轨道，看起来就像被什么挡住。
func _refresh_portrait() -> void:
	if _portrait == null:
		return
	var m: MageData = Mage.active_mage()
	if m == null:
		m = Mage.primary
	if m == null:
		_portrait.texture = null
		return
	var palette := "arcane"
	if m.spell != null:
		palette = Elements.palette_name(m.spell.element)
	var path := "%s/portrait_%s.png" % [UI_DIR, palette]
	if ResourceLoader.exists(path):
		_portrait.texture = load(path) as Texture2D


func _on_portrait_changed(_a: Variant = null, _b: Variant = null) -> void:
	_refresh_portrait()
