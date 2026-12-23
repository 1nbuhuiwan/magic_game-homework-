extends Area3D
## 圣殿入口。每个维度终点都能进；进入时记录该维度通关并加载 temple。
## 来源维度决定玩家是谁（森林=Sylwen，其他=对应维度主角）。
##
## 森林（2026-12-05）：四位护法全部倒下之前门是封着的；开了之后交互给两个选项：
##   ① 让我来结束这一切吧 → 进圣殿
##   ② 或许我还有些重要的东西没有看到 → 回选关界面，维度标记为已通关
##
## 其它维度（沙漠等）：打完该维度的 BOSS 就算清空，门**直接可用**，不再检查森林的
## "四力 + 四护法"封印；交互同样给上面两个选项（2026-12-21 用户要求）。
##
## 门的美术（2026-12-23）：六个维度都用新美术包 `assets/sprites/temple/gates/<维度>.png`
## （144×192 正面拱门 + 各自漩涡；森林是翠绿藤叶拱门）。没写来源的老调用方按森林取 `forest.png`；
## 只有找不到对应图时才回退到原版黄色门框（`_build_original_art`）。
## 森林门还没解封时（四力 + 四护法没齐）整体压暗，`unlock()` 后恢复原色。

const GATE_ART_DIR := "res://assets/sprites/temple/gates/"
## 新美术门的高度：和原版黄色门框一样 3.4m（底边落在门节点原点 = 地面 / 水面）
const GATE_ART_HEIGHT := 3.4
## 森林门封印中（未解锁）的美术压暗色；解锁后恢复白色
const SEALED_ART_MODULATE := Color(0.5, 0.55, 0.68)

@export var source_dimension: String = ""

var _used := false
## 四位护法全部倒下之前，门是封着的。
var unlocked: bool = false
var _label: Label3D
var _art: Sprite3D


func unlock() -> void:
	unlocked = true
	if _label != null:
		_label.text = "圣殿 · [F]"
		_label.modulate = Color(1.0, 0.92, 0.6)
	if _art != null and is_instance_valid(_art):
		_art.modulate = Color.WHITE


## 只有森林有"四力 + 四护法"的封印；其它维度进来就是已清空、门直接开。
## source_dimension 为空按森林算（老调用方不带来源时保持旧行为）。
func _is_sealed() -> bool:
	return source_dimension == "" or source_dimension == "forest"


func _ready() -> void:
	unlocked = not _is_sealed()
	collision_layer = 16
	collision_mask = 0
	add_to_group("interactable")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 3.0, 2.0)
	shape.shape = box
	add_child(shape)
	_build_art()
	var label := Label3D.new()
	_label = label
	label.text = "圣殿 · [F]" if unlocked else "圣殿"
	label.font_size = 52
	label.outline_size = 10
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position.y = 4.2
	add_child(label)


## 取门美术用的维度名：没写来源的老调用方按森林算（和 _is_sealed 的口径一致）。
func _art_dimension() -> String:
	return "forest" if source_dimension == "" or source_dimension == "forest" else source_dimension


## 门的美术：六个维度都贴自己的新美术立绘（含森林）；只有找不到对应图才回退原版黄色门框。
func _build_art() -> void:
	var tex_path := GATE_ART_DIR + _art_dimension() + ".png"
	if ResourceLoader.exists(tex_path):
		var tex: Texture2D = load(tex_path) as Texture2D
		if tex != null:
			var art := Sprite3D.new()
			art.name = "PortalArt"
			art.texture = tex
			art.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			art.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			art.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# 统一 3.4m 高：pixel_size = 3.4 / 帧高；offset.y = 半高 → 底边落在节点原点
			art.pixel_size = GATE_ART_HEIGHT / float(tex.get_height())
			art.offset = Vector2(0.0, tex.get_height() * 0.5)
			# 森林门封印中先压暗（解锁时 unlock() 恢复原色）；其它维度门本来就是开的
			if not unlocked:
				art.modulate = SEALED_ART_MODULATE
			_art = art
			add_child(art)
			return
	_build_original_art()


## 原版门：黄色发光门框方块（只有新美术缺图时兜底的旧样式）。
func _build_original_art() -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = "GateMesh"
	var bm := BoxMesh.new()
	bm.size = Vector3(2.2, 3.4, 0.6)
	mesh.mesh = bm
	mesh.position.y = 1.7
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.86, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.86, 0.35)
	mat.emission_energy_multiplier = 0.7
	mesh.material_override = mat
	add_child(mesh)


func get_prompt() -> String:
	if _is_sealed():
		var left := _guardians_left()
		var powers := _powers_left()
		if left > 0 and powers > 0:
			return "圣殿之门（还差 %d 位护法、%d 种自然力量）" % [left, powers]
		if left > 0:
			return "圣殿之门（还需让 %d 位护法安息）" % left
		if powers > 0:
			return "圣殿之门（还差 %d 种自然力量）" % powers
	return "进入圣殿"


func interact() -> void:
	if _is_sealed():
		var left := _guardians_left()
		var powers := _powers_left()
		if left > 0 or powers > 0:
			var parts: Array[String] = []
			if left > 0:
				parts.append("%d 位护法" % left)
			if powers > 0:
				parts.append("%d 种自然力量" % powers)
			DialogueSystem.say("圣殿之门",
					"门被符文封着。还差 %s——先去补齐吧。" % "、".join(parts))
			return
	if _used:
		return
	_used = true
	var src := source_dimension if source_dimension != "" else Dimensions.current_id
	var box := get_tree().get_first_node_in_group("dialogue_box")
	if box != null and box.has_method("show_choices"):
		_choice_src = src
		box.show_choices("圣殿之门", "门缝里透出的光落在你身上。", [
			"让我来结束这一切吧",
			"或许我还有些重要的东西没有看到",
		], _on_choice)
	else:
		TempleProgress.enter_temple(src)


var _choice_src: String = ""


## 选完之后的去向。**不在按钮的 pressed 信号里直接换场景**：
## 先等一帧（按钮/对话框正在被释放），再切，避免"对象已释放"崩溃。
func _on_choice(index: int) -> void:
	var src := _choice_src if _choice_src != "" else source_dimension
	if index == 0:
		TempleProgress.enter_temple.call_deferred(src)
	else:
		TempleProgress.mark_cleared(src)
		SceneRouter.go_to.call_deferred("res://scenes/ui/dimension_menu.tscn", 0.5)


## 还差几位护法（关卡不在时按 0 算，方便在圣殿/测试里直接用门）。
func _guardians_left() -> int:
	var level := get_tree().get_first_node_in_group("level")
	if level != null and level.has_method("guardians_left"):
		return int(level.guardians_left())
	return 0


func _powers_left() -> int:
	var level := get_tree().get_first_node_in_group("level")
	if level != null and level.has_method("powers_left"):
		return int(level.powers_left())
	return maxi(0, 4 - ForestPowers.count())
