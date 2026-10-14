extends Control
## 魔法师祝福选择。
##
## 房间背景是用代码照着参考图的画法画的（tools/gen_menu_scene.py）：
## 砖墙、灭点透视地板、石台、青苔、金属边框。人物是独立的精灵，
## 所以能逐个高亮、逐个点击 —— 这是个真场景，不是贴图。
##
## 修女那一格代表"不携带祝福"：她只负责祈祷。

const UI_DIR := "res://assets/sprites/ui"

## 站位：主法师下标（-1 = 修女）、横向中心、脚底高度、身高，都是占屏比例。
const SPOTS := [
	{"mage": 1, "x": 0.128, "feet": 0.665, "height": 0.40, "sprite": "ice"},
	{"mage": 2, "x": 0.212, "feet": 0.95, "height": 0.50, "sprite": "wind"},
	{"mage": 0, "x": 0.478, "feet": 0.86, "height": 0.54, "sprite": "fire"},
	{"mage": -1, "x": 0.628, "feet": 0.79, "height": 0.46, "sprite": "nun"},
	{"mage": 3, "x": 0.818, "feet": 0.86, "height": 0.48, "sprite": "arcane"},
]

@onready var stage: Control = $Stage
@onready var banner: Label = $Banner/Title

var _picked: int = -1
var _figures: Array[TextureRect] = []
var _marks: Array[Control] = []
var _frames: Array[Panel] = []


## 优先用从参考图抠出来的立绘（tools/cut_ref_sprites.py），
## 抠图不存在时退回自己画的那套。
func _hero_path(name: String) -> String:
	var cut := "%s/ref_hero_%s.png" % [UI_DIR, name]
	if ResourceLoader.exists(cut):
		return cut
	return "%s/hero_%s.png" % [UI_DIR, name]


func _ready() -> void:
	for i in SPOTS.size():
		_build_figure(i)
	_refresh()


func _build_figure(index: int) -> void:
	var spot: Dictionary = SPOTS[index]
	var height: float = spot["height"]

	# 脚下的站位方块
	var mark := TextureRect.new()
	mark.texture = load("%s/tile_mark.png" % UI_DIR)
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stretch_rect(mark, spot["x"], spot["feet"] - 0.055, 0.15, 0.11)
	stage.add_child(mark)
	_marks.append(mark)

	# 选中框
	var frame := Panel.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.86, 0.4, 0.14)
	style.border_width_left = 4
	style.border_width_top = 4
	style.border_width_right = 4
	style.border_width_bottom = 4
	style.border_color = Color(1.0, 0.88, 0.45, 0.95)
	frame.add_theme_stylebox_override("panel", style)
	_stretch_rect(frame, spot["x"], spot["feet"] - height, height * 0.62, height)
	stage.add_child(frame)
	_frames.append(frame)

	# 立绘
	var hero := TextureRect.new()
	hero.texture = load(_hero_path(spot["sprite"]))
	hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_stretch_rect(hero, spot["x"], spot["feet"] - height, height * 0.62, height)
	stage.add_child(hero)
	_figures.append(hero)

	# 点击区（比立绘宽一点，好点）
	var hit := Button.new()
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	_stretch_rect(hit, spot["x"], spot["feet"] - height, 0.16, height)
	hit.pressed.connect(_pick.bind(index))
	stage.add_child(hit)


## 按比例摆一个控件：x 是中心线，y 是上边。
func _stretch_rect(node: Control, center_x: float, top: float, width: float, height: float) -> void:
	node.anchor_left = center_x - width * 0.5
	node.anchor_right = center_x + width * 0.5
	node.anchor_top = top
	node.anchor_bottom = top + height


func _pick(index: int) -> void:
	_picked = index
	_refresh()


func _refresh() -> void:
	for i in _figures.size():
		var on := i == _picked
		_figures[i].modulate = Color(1.15, 1.12, 1.05) if on else Color(0.62, 0.62, 0.72)
		_marks[i].modulate = Color(1.3, 1.2, 0.7) if on else Color(0.55, 0.55, 0.6)
		_frames[i].visible = on
	banner.text = "选择你的魔法师祝福"


func _on_start() -> void:
	if _picked < 0:
		Mage.set_loadout(Mage.primary_index, -1)
	else:
		Mage.set_loadout(Mage.primary_index, SPOTS[_picked]["mage"])
	# 走到这里 = 新游戏。等级和经验从头算，旧的存档点也作废
	# （想接着上次的进度就回维度界面点「继续游戏」）。
	GameState.reset_all()
	SaveSystem.delete_save()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_back() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cancel"):
		# 先标记已处理，再换场景 —— change_scene_to_file 会立刻把当前场景摘掉，
		# 之后再调 get_viewport() 就是 null 了。
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
