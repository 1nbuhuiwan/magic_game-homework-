extends Node3D
## 角色头顶的信息牌：出战加护 + 等级 + 法术/耐受摘要。
##
## 为什么放头顶：左下角那排表盘本来就挤，两行长句会压住血条和头像；
## 而玩家看"我现在是谁、几级、什么法术"时，视线本来就在角色身上。
##
## HUD 那边只留**操作提示**（K 普攻 / J 元素）—— 那是要边看边按键的信息，
## 跟着屏幕走比跟着角色走更合理。
##
## 数据来源只有单例：`Mage`（加护）+ `GameState.level`（等级）+ `MageData.summary()`（摘要）。
## 形状：两行各自一个 Label3D（字号/颜色不同），都做 billboard 并**关掉深度测试**，
## 免得被树挡掉；两行都以 x=0 居中。

const PIXEL_SIZE := 0.0055
const NAME_PX := 72
const DETAIL_PX := 44
const NAME_Y := 0.80
const DETAIL_Y := 0.28
const MUTED := Color(0.88, 0.86, 0.80)
const OUTLINE := Color(0.05, 0.04, 0.08, 0.95)

var _name: Label3D
var _detail: Label3D


func _ready() -> void:
	_name = _make_label(NAME_PX, NAME_Y)
	_detail = _make_label(DETAIL_PX, DETAIL_Y)
	_detail.modulate = MUTED

	# 加护切换 / 获得新加护 / 换出战组合 / 升级 —— 都会改这行字
	Mage.active_changed.connect(func(_active: MageData) -> void: _refresh())
	Mage.acquired_changed.connect(func(_primary: MageData, _list: Array) -> void: _refresh())
	Mage.loadout_changed.connect(func(_primary: MageData) -> void: _refresh())
	EventBus.player_leveled_up.connect(func(_level: int) -> void: _refresh())
	EventBus.micro_spirit_acquired.connect(func(_name: String) -> void: _refresh())

	_refresh()


func _refresh() -> void:
	if _name == null:
		return
	var active := Mage.active_mage()
	if active == null:
		_name.text = ""
		_detail.text = ""
		visible = false
		return

	# 第一行：加护名 + 等级（等级用同一行的浅色，靠字重区分不出来就用字号差）
	_name.text = "%s　Lv.%d" % [active.display_name, GameState.level]
	# 元素色提亮一点当文字色：原色偏深（尤其火），压在土路上看不清
	_name.modulate = (Elements.ui_color(active.spell.element).lightened(0.34)
			if active.spell != null else Color(1.0, 0.94, 0.84))

	# 第二行：法术 + 耐受加成；维度主角只报法术名（数值在左下角表盘上）
	var detail := _spaced(active.summary())
	if HeroStats.active() and active.spell != null:
		detail = active.spell.display_name
	# 加护数只在"已有额外元素"时才值得占地方（开局只有初始那只，不必提醒）
	var gained := Mage.acquired_data().size()
	if gained > 1 and Mage.all.size() > 1:
		detail += "　·　加护 %d/%d" % [gained, Mage.all.size()]
	_detail.text = detail
	visible = true


## 摘要里的分隔符换成宽一点的空格，读起来不挤（"燃火弹 · 温度耐受 +6"）。
func _spaced(summary: String) -> String:
	return summary.replace(" · ", "　·　")


## 一行 Label3D：billboard、居中、描边、不吃光。
func _make_label(font_px: int, y: float) -> Label3D:
	var label := Label3D.new()
	label.font = ThemeDB.fallback_font
	label.font_size = font_px
	label.pixel_size = PIXEL_SIZE
	label.outline_size = maxi(6, int(font_px / 3.2))
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.shaded = false
	label.double_sided = true
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.modulate = Color.WHITE
	label.outline_modulate = OUTLINE
	label.position = Vector3(0.0, y, 0.0)
	label.text = ""
	add_child(label)
	return label
