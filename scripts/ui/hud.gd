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
var _clock: float = 0.0
var _skill_ids: Array[String] = []


func _ready() -> void:
	EventBus.player_health_changed.connect(_on_health_changed)
	EventBus.player_mana_changed.connect(_on_mana_changed)
	EventBus.player_xp_changed.connect(_on_xp_changed)
	EventBus.player_leveled_up.connect(_on_leveled_up)
	EventBus.interact_target_changed.connect(_on_interact_target_changed)
	Mage.loadout_changed.connect(_on_loadout_changed)

	prompt_label.text = ""
	toast_label.text = ""
	# 空标签也会占一整行高度，没内容时收起来，面板才不会留一截空白。
	state_label.visible = false
	affinity_label.visible = false
	_skill_ids = [Skills.PRIEST, Skills.WARRIOR, Skills.HERO, Skills.MAGE]
	_sync_from_state()
	_on_loadout_changed(Mage.primary, Mage.blessing)


func _process(_delta: float) -> void:
	_clock += _delta
	_update_screen_tint()
	_update_status_banner()
	_update_weather()
	_update_affinity()
	_update_skills()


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
	# 头像和魔法师技能图标跟着主属性换色。
	var palette := "arcane"
	if primary.spell != null:
		palette = Elements.palette_name(primary.spell.element)
	portrait.texture = load("%s/portrait_%s.png" % [UI_DIR, palette])
	skill_icons[3].texture = load("%s/skill_mage_%s.png" % [UI_DIR, palette])
	var line := "法师：%s" % primary.display_name
	if blessing != null:
		line += "　＋ 祝福 %s（%.1f 倍）" % [
			blessing.display_name, Mage.BLESSING_POWER_SCALE]
	mage_label.text = "%s\n%s" % [line, primary.summary()]


func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current


func _on_mana_changed(current: float, maximum: float) -> void:
	mana_bar.max_value = maximum
	mana_bar.value = current


func _on_xp_changed(current: float, maximum: float) -> void:
	xp_bar.max_value = maximum
	xp_bar.value = current


func _on_leveled_up(level: int) -> void:
	level_label.text = "Lv.%d" % level
	_show_toast("升级！ Lv.%d" % level)


func _on_interact_target_changed(target: Node3D) -> void:
	if target == null or not is_instance_valid(target):
		prompt_label.text = ""
		return
	var label := "交互"
	if target.has_method("get_prompt"):
		label = str(target.get_prompt())
	prompt_label.text = "[E] %s" % label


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
	level_label.text = "Lv.%d" % GameState.level
