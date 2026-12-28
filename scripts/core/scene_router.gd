extends CanvasLayer
## 场景转场：淡出 → 换场景 → 淡入。
##
## 挂成 autoload，所以换场景不会把自己带走，黑幕能一路盖过去。
## 层号给到 100，压在所有界面之上（HUD 是 1、暂停 15、结算 20）。

const FADE_OUT := 0.55
const FADE_IN := 0.65

var _veil: ColorRect = null
var _busy: bool = false


func _ready() -> void:
	layer = 100
	# 暂停时也要能转场：玩家可能在暂停里点了"回维度界面"。
	process_mode = Node.PROCESS_MODE_ALWAYS
	_veil = ColorRect.new()
	_veil.anchor_right = 1.0
	_veil.anchor_bottom = 1.0
	_veil.color = Color(0, 0, 0, 0)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_veil)


## 黑幕是不是已经拉上了。
func is_covered() -> bool:
	return _veil.color.a >= 0.999


## 直接淡到全黑，停在黑屏（剧情用：被打晕之后先黑一会儿）。
func fade_to_black(duration: float = FADE_OUT) -> void:
	await _fade(1.0, duration)


## 从黑幕里亮回来。
func reveal(duration: float = FADE_IN) -> void:
	await _fade(0.0, duration)


## 换场景。duration 传 0 就是"已经黑着，直接切"。
func go_to(path: String, out_duration: float = FADE_OUT) -> void:
	if _busy:
		return
	_busy = true
	await _fade(1.0, out_duration)
	# 换场景前一定要解除暂停，不然新场景一进去就是冻住的。
	get_tree().paused = false
	var err := get_tree().change_scene_to_file(path)
	if err != OK:
		# 路径写错等情况：黑幕要退回去、_busy 要复位，
		# 否则之后所有跳转都会静默失败、游戏假死（审查 M4）。
		push_error("场景切换失败：%s（%s）" % [path, error_string(err)])
		_busy = false
		await _fade(0.0, FADE_IN)
		return
	# 等两帧：一帧给场景树换人，一帧给新场景的 _ready 摆好位置。
	await get_tree().process_frame
	await get_tree().process_frame
	await _fade(0.0, FADE_IN)
	_busy = false


func _fade(target: float, duration: float) -> void:
	if duration <= 0.0:
		_veil.color.a = target
		return
	var tween := create_tween()
	tween.tween_property(_veil, "color:a", target, duration)
	await tween.finished
