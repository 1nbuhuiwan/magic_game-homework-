extends VBoxContainer
## 一条生存数值的显示组件：渐变条 + 上下边界 + 当前值游标 + 一行文字。
##
## 边界之外的两段会被压暗，所以**亮着的那一段就是安全区**。
## 边界随等级变宽、随法师变宽变窄时，能当场看见它在动。
##
## 颜色从 SurvivalStat 上取，所以加新数值不用改这个脚本。

@export var stat_id: String = ""
@export var title: String = ""

@onready var bar: Control = $Bar
@onready var track: TextureRect = $Bar/Track
@onready var low_edge: ColorRect = $Bar/LowEdge
@onready var high_edge: ColorRect = $Bar/HighEdge
@onready var marker: ColorRect = $Bar/Marker
@onready var caption: Label = $Caption

var _stat: SurvivalStat = null


func _ready() -> void:
	_stat = Survival.get_stat(stat_id)
	if _stat == null:
		push_warning("StatGauge 找不到数值：%s" % stat_id)
		return
	_build_gradient()
	_refresh()


func _process(_delta: float) -> void:
	_refresh()


func _build_gradient() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gradient.colors = PackedColorArray([_stat.color_low, _stat.color_mid, _stat.color_high])
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	track.texture = texture


func _refresh() -> void:
	if _stat == null:
		return

	var width := bar.size.x
	if width > 1.0:
		var low := _stat.lower_bound() / 100.0
		var high := _stat.upper_bound() / 100.0
		var height := bar.size.y
		low_edge.position = Vector2.ZERO
		low_edge.size = Vector2(maxf(0.0, low * width), height)
		high_edge.position = Vector2(high * width, 0.0)
		high_edge.size = Vector2(maxf(0.0, (1.0 - high) * width), height)
		var ratio := clampf(_stat.value / 100.0, 0.0, 1.0)
		marker.position.x = clampf(ratio * width - 1.5, 0.0, maxf(0.0, width - 3.0))
		marker.size = Vector2(3.0, height)

	var over := _stat.over_severity()
	var under := _stat.under_severity()
	var state := ""
	var marker_color := Color(0.95, 0.96, 1.0)
	if over > 0.0:
		state = "  %s!" % _stat.over_name
		marker_color = _stat.color_high
	elif under > 0.0:
		state = "  %s!" % _stat.under_name
		marker_color = _stat.color_low
	marker.color = marker_color
	caption.text = "%s %d   耐受 %d~%d%s" % [
		title, roundi(_stat.value),
		roundi(_stat.lower_bound()), roundi(_stat.upper_bound()), state]
