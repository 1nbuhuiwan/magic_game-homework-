extends Control
## 开局菜单：选一位主魔法师 + 一位祝福魔法师。
##
## 两张列表都是从 resources/mages/ 扫出来的，加一位法师不用改这个界面。
## 选完写进 Mage 这个单例，再由它带着组合去加载 main.tscn。

@onready var primary_list: VBoxContainer = $Layout/Columns/PrimaryColumn/PrimaryList
@onready var blessing_list: VBoxContainer = $Layout/Columns/BlessingColumn/BlessingList
@onready var info_label: Label = $Layout/Info/InfoMargin/InfoLabel
@onready var start_button: Button = $Layout/StartButton

var _primary_buttons: Array[Button] = []
var _blessing_buttons: Array[Button] = []
var _primary_index: int = 0
## -1 = 不携带祝福
var _blessing_index: int = -1


func _ready() -> void:
	start_button.pressed.connect(_start_game)
	_build_primary_column()
	_build_blessing_column()
	# 默认给一组双元素，一进游戏就能看到祝福在打。
	_select(_clamp_primary(1), _clamp_blessing(2))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		_start_game()
		get_viewport().set_input_as_handled()


func _build_primary_column() -> void:
	var group := ButtonGroup.new()
	for i in Mage.all.size():
		var button := _make_button(Mage.all[i].display_name, group)
		button.pressed.connect(_on_primary_picked.bind(i))
		primary_list.add_child(button)
		_primary_buttons.append(button)


func _build_blessing_column() -> void:
	var group := ButtonGroup.new()
	# 第 0 项是"不带祝福"，方便只玩单元素。
	var button := _make_button("不携带祝福", group)
	button.pressed.connect(_on_blessing_picked.bind(-1))
	blessing_list.add_child(button)
	_blessing_buttons.append(button)
	for i in Mage.all.size():
		button = _make_button(Mage.all[i].display_name, group)
		button.pressed.connect(_on_blessing_picked.bind(i))
		blessing_list.add_child(button)
		_blessing_buttons.append(button)


func _make_button(label: String, group: ButtonGroup) -> Button:
	var button := Button.new()
	button.text = label
	button.toggle_mode = true
	button.button_group = group
	button.custom_minimum_size = Vector2(0, 42)
	button.add_theme_font_size_override("font_size", 20)
	# 默认主题的选中态太暗，看不出选了谁，自己给一套。
	button.add_theme_stylebox_override("normal", _flat(Color(0.13, 0.13, 0.19, 1)))
	button.add_theme_stylebox_override("hover", _flat(Color(0.2, 0.19, 0.3, 1)))
	button.add_theme_stylebox_override("pressed", _flat(Color(0.34, 0.27, 0.56, 1)))
	button.add_theme_color_override("font_pressed_color", Color(1, 0.96, 0.84))
	return button


func _flat(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_right = 8
	style.corner_radius_bottom_left = 8
	return style


func _on_primary_picked(index: int) -> void:
	_primary_index = index
	_apply()


func _on_blessing_picked(index: int) -> void:
	_blessing_index = index
	_apply()


func _select(primary: int, blessing: int) -> void:
	_primary_index = primary
	_blessing_index = blessing
	_apply()


func _clamp_primary(index: int) -> int:
	return clampi(index, 0, maxi(Mage.all.size() - 1, 0))


func _clamp_blessing(index: int) -> int:
	return clampi(index, -1, maxi(Mage.all.size() - 1, -1))


func _apply() -> void:
	Mage.set_loadout(_primary_index, _blessing_index)
	for i in _primary_buttons.size():
		_primary_buttons[i].set_pressed_no_signal(i == _primary_index)
	for i in _blessing_buttons.size():
		# 祝福列表的第 0 项代表"不带"，所以下标要减一。
		_blessing_buttons[i].set_pressed_no_signal(i - 1 == _blessing_index)
	_refresh_info()


func _refresh_info() -> void:
	var lines: PackedStringArray = []
	var primary := Mage.primary
	if primary != null:
		lines.append("【主魔法师】%s" % primary.display_name)
		lines.append(primary.description)
		lines.append(_stats_text(primary))
	lines.append("")
	if Mage.blessing != null:
		lines.append("【祝福】%s —— 可以使用它那一系的攻击，威力 %.1f 倍（伤害和自我推动都打折）" % [
			Mage.blessing.display_name, Mage.BLESSING_POWER_SCALE])
		lines.append(Mage.blessing.description)
		lines.append(_stats_text(Mage.blessing))
	else:
		lines.append("【祝福】不携带 —— 只有主魔法师一系的输出。")
	info_label.text = "\n".join(lines)


func _stats_text(mage: MageData) -> String:
	var lines: PackedStringArray = []
	if mage.spell != null:
		lines.append("法术：%s（伤害 %d，冷却 %.2f 秒，耗蓝 %d）" % [
			mage.spell.display_name, int(mage.spell.damage),
			mage.spell.cooldown, int(mage.spell.mana_cost)])
	var resistance: PackedStringArray = []
	for kind in mage.element_resistance:
		resistance.append("%s %.2f" % [Elements.display_name(kind), mage.element_resistance[kind]])
	if not resistance.is_empty():
		lines.append("属性抗性：" + "　".join(resistance))
	var tolerance: PackedStringArray = []
	for stat_id in mage.tolerance_bonus:
		tolerance.append("%s %+d" % [_stat_label(str(stat_id)), int(mage.tolerance_bonus[stat_id])])
	if not tolerance.is_empty():
		lines.append("耐受加成：" + "　".join(tolerance))
	return "\n".join(lines)


func _stat_label(stat_id: String) -> String:
	match stat_id:
		"temperature":
			return "温度"
		"humidity":
			return "湿度"
		"sanity":
			return "精神"
	return stat_id


func _start_game() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")
