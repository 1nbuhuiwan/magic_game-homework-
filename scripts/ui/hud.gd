extends CanvasLayer
## 抬头显示：血条、蓝条、经验条、等级、交互提示、升级飘字。
##
## 只监听 EventBus，不直接引用玩家。所以以后换角色、加第二个玩家都不用改这里。

const UI_DIR := "res://assets/sprites/ui"

@onready var health_bar: ProgressBar = $Root/LeftPanel/HealthBar
@onready var mana_bar: ProgressBar = $Root/LeftPanel/ManaBar
@onready var portrait: TextureRect = $Root/LeftPanel/Portrait
@onready var level_label: Label = $Root/LeftPanel/InfoPanel/InfoMargin/InfoLines/LevelLabel
@onready var mage_label: Label = $Root/LeftPanel/InfoPanel/InfoMargin/InfoLines/MageLabel
@onready var state_label: Label = $Root/LeftPanel/InfoPanel/InfoMargin/InfoLines/StateLabel
@onready var affinity_label: Label = $Root/LeftPanel/InfoPanel/InfoMargin/InfoLines/AffinityLabel
@onready var skill_icons: Array[TextureRect] = [
	$Root/SkillColumn/SlotPriest/Icon,
	$Root/SkillColumn/SlotWarrior/Icon,
	$Root/SkillColumn/SlotHero/Icon,
	$Root/SkillColumn/SlotMage/Icon,
]
@onready var skill_tags: Array[Label] = [
	$Root/SkillColumn/SlotPriest/Tag,
	$Root/SkillColumn/SlotWarrior/Tag,
	$Root/SkillColumn/SlotHero/Tag,
	$Root/SkillColumn/SlotMage/Tag,
]
@onready var fog: TextureRect = $Root/Fog
@onready var haze: TextureRect = $Root/Haze
@onready var xp_bar: ProgressBar = $Root/LeftPanel/InfoPanel/InfoMargin/InfoLines/XpBar
@onready var prompt_label: Label = $Root/PromptLabel
@onready var toast_label: Label = $Root/ToastLabel
@onready var screen_tint: ColorRect = $Root/ScreenTint

## 全屏色偏的强度上限。三条数值里最严重的那个决定染色。
const SCREEN_TINT_STRENGTH := 0.15

var _toast_tween: Tween = null
var _level_label: Label = null
var _boss_panel: Control = null
var _boss_bar: ProgressBar = null
var _boss_name: Label = null
var _level: Node = null
var _boss: Node = null
var _clock: float = 0.0
var _skill_ids: Array[String] = []


func _ready() -> void:
	EventBus.player_health_changed.connect(_on_health_changed)
	EventBus.player_mana_changed.connect(_on_mana_changed)
	EventBus.player_xp_changed.connect(_on_xp_changed)
	EventBus.player_leveled_up.connect(_on_leveled_up)
	EventBus.interact_target_changed.connect(_on_interact_target_changed)
	Mage.loadout_changed.connect(_on_loadout_changed)
	Mage.active_changed.connect(_on_active_changed)
	SaveSystem.game_saved.connect(_on_game_saved)
	SaveSystem.game_loaded.connect(_on_game_loaded)
	SaveSystem.load_failed.connect(_on_load_failed)
	EventBus.checkpoint_saved.connect(_on_checkpoint_saved)

	prompt_label.text = ""
	toast_label.text = ""
	# 空标签也会占一整行高度，没内容时收起来，面板才不会留一截空白。
	state_label.visible = false
	affinity_label.visible = false
	_skill_ids = [Skills.PRIEST, Skills.WARRIOR, Skills.HERO, Skills.MAGE]
	# 关卡计时横幅（搭在代码里，省得改场景）
	_level_label = Label.new()
	_level_label.anchor_left = 0.5
	_level_label.anchor_right = 0.5
	_level_label.offset_left = -200.0
	_level_label.offset_right = 200.0
	_level_label.offset_top = 18.0
	_level_label.offset_bottom = 62.0
	_level_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_label.add_theme_font_size_override("font_size", 30)
	_level_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.75))
	_level_label.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.1))
	_level_label.add_theme_constant_override("outline_size", 10)
	$Root.add_child(_level_label)
	_build_boss_bar()
	_sync_from_state()
	_on_loadout_changed(Mage.primary, Mage.blessing)


func _process(_delta: float) -> void:
	_clock += _delta
	_update_screen_tint()
	_update_status_banner()
	_update_weather()
	_update_affinity()
	_update_skills()
	_update_level_banner()


## 技能槽：可以放时显示按键字母，冷却中显示剩余秒数，生效中高亮。
## 魔法师那格还没实装，画成灰的。
func _update_skills() -> void:
	for i in _skill_ids.size():
		var id := _skill_ids[i]
		var icon := skill_icons[i]
		var tag := skill_tags[i]
		if not Skills.is_implemented(id):
			icon.modulate = Color(0.45, 0.45, 0.52, 0.75)
			tag.text = "未装"
			tag.add_theme_color_override("font_color", Color(0.7, 0.7, 0.78, 0.8))
			continue
		var key: String = Skills.slots[id]["key"]
		if Skills.is_active(id):
			icon.modulate = Color(1.35, 1.25, 0.85)
			tag.text = "%d" % ceili(Skills.active_left(id))
			tag.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))
		elif Skills.cooldown_left(id) > 0.0:
			icon.modulate = Color(0.5, 0.5, 0.62)
			tag.text = "%d" % ceili(Skills.cooldown_left(id))
			tag.add_theme_color_override("font_color", Color(0.92, 0.92, 1.0))
		else:
			icon.modulate = Color.WHITE
			tag.text = key
			tag.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))


## 湿度用"看得见的东西"来表达，而不是只在条上跳数字：
## 过湿 → 屏幕边缘压上水汽；过干 → 画面浮起热浪。
## 水汽会真的挡住屏幕边缘来的敌人，所以这是实打实的视野惩罚。
func _update_weather() -> void:
	var wet := PlayerEffects.severity(Survival.HUMIDITY, true)
	var dry := PlayerEffects.severity(Survival.HUMIDITY, false)
	fog.modulate = Color(0.86, 0.93, 1.0, 0.92 * wet)
	# 轻微脉动，看起来才像在流动而不是贴了张图
	var pulse := 0.72 + 0.28 * sin(_clock * 2.2)
	haze.modulate = Color(1.0, 0.93, 0.82, 0.42 * dry * pulse)


## 冰系亲和：又湿又冷时结冰效率高，冰属性攻速提升。
func _update_affinity() -> void:
	var affinity := PlayerEffects.ice_affinity()
	if affinity <= 0.01:
		affinity_label.text = ""
		affinity_label.visible = false
		return
	affinity_label.visible = true
	affinity_label.text = "冰系亲和 +%d%%" % roundi(
			affinity * PlayerEffects.ICE_AFFINITY_MAX_BONUS * 100.0)


## 关卡计时：存活阶段倒计时，BOSS 阶段改显示 BOSS。
func _update_level_banner() -> void:
	if _level_label == null:
		return
	if _level == null or not is_instance_valid(_level):
		_level = get_tree().get_first_node_in_group("level")
		if _level == null:
			_level_label.text = ""
			_set_boss_bar(false)
			return
	if _level.phase == 1:      # Phase.BOSS
		_level_label.text = "BOSS"
		_level_label.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45))
		_update_boss_bar()
	elif _level.phase == 2:    # Phase.CLEARED
		_level_label.text = "第一关 · 通关"
		_level_label.add_theme_color_override("font_color", Color(0.65, 1.0, 0.7))
		_set_boss_bar(false)
	elif _level.phase == 3:    # Phase.MYSTERY
		# 打完之后冒出来的那个东西。身份不明，所以只显示问号。
		_level_label.text = "？？？"
		_level_label.add_theme_color_override("font_color", Color(0.78, 0.62, 1.0))
		_set_boss_bar(false)
	else:
		var t: float = _level.time_left
		_level_label.text = "存活 %d:%02d" % [int(t) / 60, int(t) % 60]
		_level_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.75))
		_set_boss_bar(false)


## BOSS 血条：BOSS 没出现时整块收起来，出现了才挤到顶部横幅下面。
func _build_boss_bar() -> void:
	_boss_panel = Control.new()
	_boss_panel.anchor_left = 0.5
	_boss_panel.anchor_right = 0.5
	_boss_panel.offset_left = -260.0
	_boss_panel.offset_right = 260.0
	_boss_panel.offset_top = 62.0
	_boss_panel.offset_bottom = 116.0
	_boss_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Root.add_child(_boss_panel)

	_boss_name = Label.new()
	_boss_name.anchor_left = 0.0
	_boss_name.anchor_right = 1.0
	_boss_name.offset_bottom = 32.0
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.text = "森林巨熊"
	_boss_name.add_theme_font_size_override("font_size", 24)
	_boss_name.add_theme_color_override("font_color", Color(1.0, 0.82, 0.72))
	_boss_name.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.06))
	_boss_name.add_theme_constant_override("outline_size", 8)
	_boss_panel.add_child(_boss_name)

	var frame := PanelContainer.new()
	frame.anchor_left = 0.0
	frame.anchor_right = 1.0
	frame.offset_top = 34.0
	frame.offset_bottom = 58.0
	_boss_panel.add_child(frame)

	_boss_bar = ProgressBar.new()
	_boss_bar.min_value = 0.0
	_boss_bar.max_value = 1.0
	_boss_bar.value = 1.0
	_boss_bar.show_percentage = false
	_boss_bar.custom_minimum_size = Vector2(0.0, 20.0)
	_boss_bar.add_theme_stylebox_override("fill", _bar_fill_style(Color(0.72, 0.16, 0.20)))
	_boss_bar.add_theme_stylebox_override("background", _bar_bg_style())
	frame.add_child(_boss_bar)
	_set_boss_bar(false)


func _bar_fill_style(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.corner_radius_top_left = 3
	s.corner_radius_top_right = 3
	s.corner_radius_bottom_left = 3
	s.corner_radius_bottom_right = 3
	return s


func _bar_bg_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.09, 0.07, 0.12, 0.85)
	s.border_color = Color(0.55, 0.48, 0.65, 0.9)
	s.set_border_width_all(2)
	s.set_corner_radius_all(3)
	return s


func _set_boss_bar(visible_now: bool) -> void:
	if _boss_panel != null:
		_boss_panel.visible = visible_now


func _update_boss_bar() -> void:
	if _boss == null or not is_instance_valid(_boss):
		_boss = get_tree().get_first_node_in_group("boss")
	if _boss == null or not is_instance_valid(_boss):
		_set_boss_bar(false)
		return
	_set_boss_bar(true)
	var mx: float = maxf(1.0, _boss.max_health)
	_boss_bar.value = clampf(_boss.health / mx, 0.0, 1.0)
	# 满血是深红，掉得越多越往亮橙走，一眼能看出剩多少
	var t := clampf(_boss.health / mx, 0.0, 1.0)
	_boss_bar.add_theme_stylebox_override("fill",
			_bar_fill_style(Color(0.80, 0.14, 0.18).lerp(Color(1.0, 0.62, 0.16), 1.0 - t)))


## 精神状态是限时的，所以要显示"是什么 + 还剩几秒"。
## 后遗症用灰色，正在爆发用暖色，一眼能分出自己是在爽还是在挨罚。
func _update_status_banner() -> void:
	var report := Statuses.active_report()
	if report.is_empty():
		state_label.text = ""
		state_label.visible = false
		return
	var parts: PackedStringArray = []
	var active := false
	for entry in report:
		parts.append("%s %.1fs" % [entry["name"], entry["remaining"]])
		if not entry["aftermath"]:
			active = true
	state_label.text = "  ".join(parts)
	state_label.visible = true
	state_label.add_theme_color_override("font_color",
			Color(1.0, 0.82, 0.45) if active else Color(0.68, 0.68, 0.74))


## 三条数值里最严重的那条决定屏幕染色。
## 玩家应该是先"感觉不对"，再低头看是哪一条出事。
func _update_screen_tint() -> void:
	var worst := 0.0
	var color := Color.WHITE
	for stat: SurvivalStat in Survival.stats.values():
		var over := stat.over_severity()
		if over > worst:
			worst = over
			color = stat.color_high
		var under := stat.under_severity()
		if under > worst:
			worst = under
			color = stat.color_low
	screen_tint.color = Color(color.r, color.g, color.b, SCREEN_TINT_STRENGTH * worst)


func _on_loadout_changed(primary: MageData, blessing: MageData) -> void:
	if primary == null:
		mage_label.text = ""
		return
	_refresh_mage_label()


## TAB 切了出手权：整块面板换成当前出战的那位。
func _on_active_changed(active: MageData, is_blessing: bool) -> void:
	_refresh_mage_label()
	if active == null:
		return
	var tag := "祝福 · %.1f 倍" % Mage.BLESSING_POWER_SCALE if is_blessing else "主法师"
	_show_toast("切换 → %s（%s）" % [active.display_name, tag])


func _refresh_mage_label() -> void:
	var primary := Mage.primary
	if primary == null:
		mage_label.text = ""
		return
	var active := Mage.active_mage()
	# 头像和魔法师技能图标跟着**当前出战**的那位换色。
	var palette := "arcane"
	if active != null and active.spell != null:
		palette = Elements.palette_name(active.spell.element)
	portrait.texture = load("%s/portrait_%s.png" % [UI_DIR, palette])
	skill_icons[3].texture = load("%s/skill_mage_%s.png" % [UI_DIR, palette])
	var tag := "祝福 · %.1f 倍" % Mage.BLESSING_POWER_SCALE if Mage.active_is_blessing else "主"
	var line := "出战：%s（%s）" % [active.display_name if active else "无", tag]
	if Mage.blessing != null:
		line += "　TAB ⇄"
	var summary := active.summary() if active != null else ""
	mage_label.text = "%s\n%s" % [line, summary]
	# 换法师可能换了基础弹数，等级那一行跟着重算。
	_refresh_level_label(GameState.level)


func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current


func _on_mana_changed(current: float, maximum: float) -> void:
	mana_bar.max_value = maximum
	mana_bar.value = current


func _on_xp_changed(current: float, maximum: float) -> void:
	xp_bar.max_value = maximum
	xp_bar.value = current
	# 读档之后等级是直接改的，不会走 _on_leveled_up，
	# 所以这里也刷一下，免得等级那一行停在上一次的值。
	_refresh_level_label(GameState.level)


func _on_leveled_up(level: int) -> void:
	_refresh_level_label(level)
	# 弹丸数变了才特意报出来 —— 这是升级里最直观的那一下。
	var before := _pellet_count(level - 1)
	var now := _pellet_count(level)
	if now > before:
		_show_toast("升级！ Lv.%d　弹幕 +%d（共 %d 发）"
			% [level, now - before, now])
	else:
		_show_toast("升级！ Lv.%d" % level)


## 等级那一行带上当前弹幕数，玩家能看见自己正在变成移动炮台。
func _refresh_level_label(level: int) -> void:
	level_label.text = "Lv.%d　弹丸 %d 发" % [level, _pellet_count(level)]


## 当前出战法术一次打几发。
func _pellet_count(level: int) -> int:
	var spell := Mage.active_spell()
	var base := spell.projectile_count if spell != null else 1
	return Progression.projectile_count(base, level)


func _on_interact_target_changed(target: Node3D) -> void:
	if target == null or not is_instance_valid(target):
		prompt_label.text = ""
		return
	var label := "交互"
	if target.has_method("get_prompt"):
		label = str(target.get_prompt())
	prompt_label.text = "[F] %s" % label


func _on_game_saved() -> void:
	_show_toast("已存档")


## 到小镇了。这里是存档点，说清楚一点，别和 F5 手动存档混起来。
func _on_checkpoint_saved() -> void:
	_show_toast("存档点 · Lv.%d 已记录" % GameState.level)


func _on_game_loaded() -> void:
	_show_toast("已读档")


func _on_load_failed(reason: String) -> void:
	_show_toast("读档失败：%s" % reason)


func _show_toast(message: String) -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	toast_label.text = message
	toast_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_toast_tween = create_tween()
	_toast_tween.tween_interval(0.9)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.6)


func _sync_from_state() -> void:
	_on_health_changed(GameState.health, GameState.max_health)
	_on_mana_changed(GameState.mana, GameState.max_mana)
	_on_xp_changed(GameState.xp, GameState.xp_to_next)
	_refresh_level_label(GameState.level)
