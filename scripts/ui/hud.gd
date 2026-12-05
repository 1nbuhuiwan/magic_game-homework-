extends CanvasLayer
## 抬头显示。整套界面在代码里搭 —— 布局改动频繁，写场景文件反而更难维护。
##
## 布局（按 2026-10-08 定的稿）：
##   左下 · 三只橙色弧形表盘（温度/湿度/精神）+ 头像（外圈绿环＝经验）+ 红血条 + 蓝条
##   底部中间 · 四个技能格（X 牧师 / C 战士 / V 勇者 / E 出战魔法书）
##   右下 · 魔法书转盘：出战那本摊开、其余合上
##   右上 · 小地图
##   顶部中间 · 关卡横幅（存活倒计时 / BOSS / ？？？）+ BOSS 血条

const UI_DIR := "res://assets/sprites/ui"
const BOOK_DIR := "res://assets/sprites/ui/books"
const SCROLL_DIR := "res://assets/sprites/ui/scrolls"
const SKILL_KEYS := ["N", "M", "I", "E"]
const SKILL_SIZE := Vector2(48, 48)
const BOOK_SLOT_H := 44.0
const MINIMAP_SIZE := 168.0
## 小地图相机的正交视野（世界单位）。关卡更小时会按地图尺寸收窄。
const MINIMAP_VIEW := 92.0

# 底部左上的数值表盘
const GAUGE_Y := 674.0
const PORTRAIT_Y := 766.0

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
var _xp_ring: Control
var _xp_fill: TextureProgressBar
var _xp_levelup: TextureRect
var _xp_flash_left: float = 0.0
var _skill_icons: Array[TextureRect] = []
var _skill_tags: Array[Label] = []
var _book_icons: Array[TextureRect] = []
var _book_names: Array[Label] = []
var _book_holder: Control
var _minimap_rect: TextureRect
var _minimap_dot: ColorRect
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
	SpellBook.rotated.connect(func(): _refresh_books(true))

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

	_refresh_books(false)
	_sync_from_state()


func _process(delta: float) -> void:
	_update_screen_tint()
	_update_status_line()
	_update_level_banner()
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


## 左下：表盘 + 头像（外圈经验环）+ 血条蓝条
func _build_bottom_left() -> void:
	_status_line = _label(Vector2(20, GAUGE_Y - 26), Vector2(430, 24), 14,
			Color(1.0, 0.86, 0.5), HORIZONTAL_ALIGNMENT_LEFT)

	for i in 3:
		var gauge: Control = load("res://scenes/ui/stat_gauge.tscn").instantiate()
		gauge.stat_id = ["temperature", "humidity", "sanity"][i]
		gauge.title = ["温度", "湿度", "精神"][i]
		gauge.position = Vector2(20 + i * 76, GAUGE_Y)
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
		gauge.position = Vector2(20 + i * 76, GAUGE_Y)
		gauge.visible = false
		_root.add_child(gauge)
		_hero_gauges.append(gauge)
		i += 1

## 头像框 / 经验环 / 头像 / 血条 / 蓝条：**只建一次**。
## 以前它们写在 _rebuild_hero_gauges() 里，换主角（读档）会整套再 add_child 一遍，
## 旧节点既不 free 也不复用 → 每读一次档 UI 多一层（审查 S10）。
func _build_portrait_block() -> void:
	# 头像框 + 经验环
	var avatar_frame := TextureRect.new()
	avatar_frame.texture = UITheme.tex("hud/avatar_frame.png")
	avatar_frame.position = Vector2(14, PORTRAIT_Y - 6)
	avatar_frame.size = Vector2(96, 96)
	avatar_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar_frame.stretch_mode = TextureRect.STRETCH_SCALE
	avatar_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	avatar_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(avatar_frame)
	_xp_ring = Control.new()
	_xp_ring.position = Vector2(14, PORTRAIT_Y - 6)
	_xp_ring.size = Vector2(96, 96)
	_xp_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_xp_ring)
	_xp_fill = TextureProgressBar.new()
	_xp_fill.texture_under = UITheme.tex("hud/xp_ring_track_96.png")
	_xp_fill.texture_progress = UITheme.tex("hud/xp_ring_fill_96.png")
	_xp_fill.fill_mode = TextureProgressBar.FILL_CLOCKWISE
	_xp_fill.radial_initial_angle = 270.0
	_xp_fill.nine_patch_stretch = false
	_xp_fill.size = Vector2(96, 96)
	_xp_fill.max_value = 100.0
	_xp_fill.value = 0.0
	_xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_ring.add_child(_xp_fill)
	_xp_levelup = TextureRect.new()
	_xp_levelup.texture = UITheme.tex("hud/xp_ring_levelup_96.png")
	_xp_levelup.size = Vector2(96, 96)
	_xp_levelup.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_xp_levelup.stretch_mode = TextureRect.STRETCH_SCALE
	_xp_levelup.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_xp_levelup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_levelup.visible = false
	_xp_ring.add_child(_xp_levelup)

	_portrait = TextureRect.new()
	_portrait.position = Vector2(26, PORTRAIT_Y + 6)
	_portrait.size = Vector2(72, 72)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_portrait)
	_refresh_portrait()

	_hp = _bar(Vector2(116, PORTRAIT_Y + 14), Vector2(238, 16), "hp")
	_mp = _bar(Vector2(116, PORTRAIT_Y + 36), Vector2(238, 16), "mp")


## 底部中间：四个技能格
func _build_skills() -> void:
	var total := SKILL_SIZE.x * 4 + 8 * 3
	var x := (1600.0 - total) * 0.5
	# 前三格的图标是固定的团队技能；第四格（E）换成出战魔法书，见 _update_skills()
	var fixed := ["priest", "warrior", "hero"]
	for i in 4:
		var pad := Panel.new()
		pad.position = Vector2(x + i * (SKILL_SIZE.x + 8), 900.0 - SKILL_SIZE.y - 26)
		pad.size = SKILL_SIZE
		pad.add_theme_stylebox_override("panel", UITheme.slot())
		_root.add_child(pad)
		var icon := TextureRect.new()
		icon.position = Vector2(4, 3)
		icon.size = Vector2(SKILL_SIZE.x - 8, SKILL_SIZE.y - 10)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if i < 3:
			icon.texture = UITheme.tex("icons/skill/skill_%s.png" % ["n", "m", "i"][i])
		pad.add_child(icon)
		_skill_icons.append(icon)
		var tag := Label.new()
		tag.anchor_right = 1.0
		tag.offset_top = SKILL_SIZE.y - 15
		tag.offset_bottom = SKILL_SIZE.y - 1
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.add_theme_font_size_override("font_size", 12)
		tag.add_theme_color_override("font_color", Color(0.94, 0.92, 1.0))
		tag.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.1))
		tag.add_theme_constant_override("outline_size", 5)
		pad.add_child(tag)
		_skill_tags.append(tag)
		_skill_tags[i].text = SKILL_KEYS[i]


## 右下：魔法书转盘。出战那本摊开、往外挪；其余合上、暗一点。
func _build_books() -> void:
	_book_holder = Control.new()
	_book_holder.anchor_left = 1.0
	_book_holder.anchor_right = 1.0
	_book_holder.anchor_top = 1.0
	_book_holder.anchor_bottom = 1.0
	_book_holder.offset_left = -268.0
	_book_holder.offset_right = -14.0
	_book_holder.offset_top = -320.0
	_book_holder.offset_bottom = -14.0
	_book_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_book_holder)
	var wheel := TextureRect.new()
	wheel.texture = UITheme.tex("hud/wheel_base.png")
	wheel.custom_minimum_size = Vector2(254, 306)
	wheel.size = Vector2(254, 306)
	wheel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wheel.stretch_mode = TextureRect.STRETCH_SCALE
	wheel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book_holder.add_child(wheel)

	for i in SpellBook.MAX_EQUIP:
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(56, 56)
		icon.size = Vector2(56, 56)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_book_holder.add_child(icon)
		_book_icons.append(icon)
		var nm := Label.new()
		nm.size = Vector2(120, 18)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		nm.add_theme_font_size_override("font_size", 13)
		nm.add_theme_color_override("font_color", Color(0.94, 0.92, 1.0))
		nm.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.1))
		nm.add_theme_constant_override("outline_size", 5)
		_book_holder.add_child(nm)
		_book_names.append(nm)


## 右上：小地图。一个俯视的正交相机渲染到 SubViewport，再贴到角上。
func _build_minimap() -> void:
	var frame := Panel.new()
	frame.anchor_left = 1.0
	frame.anchor_right = 1.0
	frame.offset_left = -MINIMAP_SIZE - 22.0
	frame.offset_right = -22.0
	frame.offset_top = 22.0
	frame.offset_bottom = MINIMAP_SIZE + 22.0
	frame.add_theme_stylebox_override("panel", UITheme.minimap())
	_root.add_child(frame)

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
	var frame_art := TextureRect.new()
	frame_art.texture = UITheme.tex("hud/minimap_frame_clear.png")
	frame_art.position = Vector2.ZERO
	frame_art.size = Vector2(MINIMAP_SIZE, MINIMAP_SIZE)
	frame_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame_art.stretch_mode = TextureRect.STRETCH_SCALE
	frame_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(frame_art)

	# 玩家点会按相机夹取后的位置偏移，不再永远钉在中心
	_minimap_dot = ColorRect.new()
	_minimap_dot.position = Vector2(MINIMAP_SIZE * 0.5 - 3, MINIMAP_SIZE * 0.5 - 3)
	_minimap_dot.size = Vector2(6, 6)
	_minimap_dot.color = Color(1.0, 0.92, 0.5)
	_minimap_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_minimap_dot)


## 顶部横幅、BOSS 血条、提示、飘字
func _build_banners() -> void:
	# 基准分辨率固定 1600x900（canvas_items 拉伸），所以这里直接把坐标写死，
	# 不用锚点 —— 先给 position 再改 anchor_right 会把矩形拉成两倍宽，文字直接飞出屏幕。
	_level_banner = _label(Vector2(0, 18), Vector2(1600, 44), 30,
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
	_prompt.position = Vector2(0, 768)
	_prompt.size = Vector2(1600, 30)
	_toast = _label(Vector2(0, 0), Vector2(1600, 30), 22,
			Color(1.0, 0.96, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	_toast.position = Vector2(0, 728)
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


func _box_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(5)
	return s


## 头像外面那圈绿环＝经验值；v11 用轨道/填充/升级三张图。
func _draw_xp_ring() -> void:
	if _xp_fill == null:
		return
	var ratio := clampf(GameState.xp / maxf(GameState.xp_to_next, 0.001), 0.0, 1.0)
	_xp_fill.value = ratio * 100.0


# ── 魔法书转盘 ─────────────────────────────────────────────────────────


## 重排六本书。`animate` = 转动一格时带过渡。
func _refresh_books(animate: bool = false) -> void:
	if _book_holder == null:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if animate:
		_tween = create_tween()
		_tween.set_parallel(true)
	for i in SpellBook.MAX_EQUIP:
		var id: String = SpellBook.equipped[i]
		var icon := _book_icons[i]
		var nm := _book_names[i]
		if id == "":
			icon.visible = false
			nm.visible = false
			continue
		icon.visible = true
		nm.visible = true
		var active := i == SpellBook.active_slot
		icon.texture = load(_icon_path(id, active))
		icon.pivot_offset = Vector2(28, 28)
		var target_pos := Vector2(30.0 if active else 132.0, 26.0 + i * BOOK_SLOT_H)
		var target_scale := Vector2(1.45, 1.45) if active else Vector2.ONE
		var target_alpha := Color(1, 1, 1, 1) if active else Color(0.60, 0.60, 0.70, 0.85)
		nm.text = str(SpellBook.books[id]["name"]) if active else ""
		nm.position = Vector2(60.0, target_pos.y + 14.0)
		if animate and icon.has_meta("placed"):
			_tween.tween_property(icon, "position", target_pos, 0.24) \
					.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_tween.tween_property(icon, "scale", target_scale, 0.24)
			_tween.tween_property(icon, "modulate", target_alpha, 0.24)
		else:
			icon.position = target_pos
			icon.scale = target_scale
			icon.modulate = target_alpha
		icon.set_meta("placed", true)


## 出战格里可能是魔法书，也可能是普通卷轴 —— 图标各在各的目录，
## 而且只有魔法书有"摊开"那张（books/open/）。
func _icon_path(id: String, active: bool) -> String:
	if SpellBook.is_scroll(id):
		return "res://assets/ui/icons/scroll/scroll_%s.png" % ("blessed" if SpellBook.is_blessed(id) else "normal")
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
			_skill_icons[3].texture = load("res://assets/sprites/proj_%s.png" % palette)
			_skill_tags[3].text = "J"
			_skill_icons[3].modulate = Color(1, 1, 1, 1)
			continue
		if i == 3:
			# E 放出战格的魔法书；那一格要是装的是普通卷轴，就改成 K 手动放。
			var aid := SpellBook.active_id()
			_skill_icons[3].texture = load(_icon_path(aid, false)) if aid != "" else null
			if SpellBook.is_scroll(aid):
				key = "K"
				cd = 0.0
			else:
				cd = float(SpellBook.cooldowns.get(aid, 0.0))
		if cd > 0.05:
			_skill_tags[i].text = "%.0f" % ceilf(cd)
		else:
			_skill_tags[i].text = key
		if Skills.is_active(id):
			_skill_icons[i].modulate = Color(1.35, 1.28, 0.92)
		elif cd > 0.05:
			_skill_icons[i].modulate = Color(0.55, 0.55, 0.62)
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
	var ratio := clampf(_boss.health / mx, 0.0, 1.0)
	_boss_bar.max_value = mx
	_boss_bar.value = _boss.health
	var f := StyleBoxFlat.new()
	f.bg_color = Color(0.80, 0.14, 0.18).lerp(Color(1.0, 0.62, 0.16), 1.0 - ratio)
	f.set_corner_radius_all(4)
	_boss_bar.add_theme_stylebox_override("fill", f)


## 小地图相机跟主角，但夹在地图边界内；玩家点按相对位置偏移。
## 边界由关卡自己的 `minimap_bounds()` 声明（世界坐标）。
## ⚠️ 那个矩形要和地形**真的重合**（森林是以原点为中心的 200×96）：
## 声明错了相机会被夹到地图外，小地图就会一半是黑的（2026-11-25 报的就是这个）。
func _update_minimap() -> void:
	if _minimap_cam == null or not is_instance_valid(_minimap_cam):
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
				MINIMAP_SIZE * 0.5 + (p.global_position.x - cam_x) * scale - 3.0,
				MINIMAP_SIZE * 0.5 + (p.global_position.z - cam_z) * scale - 3.0)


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
		if HeroStats.has_melee():
			parts.append("K 骨刀（手动）")
	elif _is_forest_controls():
		parts.append("K 普攻 · J 元素")
	_status_line.text = "　".join(parts)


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
	_show_toast("%s 的祭坛：护法者战斗后续接入" % name)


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
	_refresh_books(false)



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
