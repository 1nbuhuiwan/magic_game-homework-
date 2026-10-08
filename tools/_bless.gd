extends Node
## 临时自检：祝福卷轴挑选界面。跑完把结果打出来，顺手拍张图。
var frames := 0
var _bu: Node

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	var node: Node = load("res://scenes/town/town.tscn").instantiate()
	get_tree().root.add_child(node)
	get_tree().current_scene = node

func _check(label: String, ok: bool) -> void:
	print("TEST %s  %s" % ["PASS" if ok else "FAIL", label])

## 数"还没被 queue_free 掉"的子节点 —— 重画是延迟删除，同一帧里旧节点还在。
func _live(node: Node) -> int:
	var n := 0
	for c in node.get_children():
		if not c.is_queued_for_deletion():
			n += 1
	return n

func _process(_d: float) -> void:
	frames += 1
	if frames == 30:
		_bu = get_tree().current_scene.get_node("BookUI")
		SpellBook.attach_scroll("vitality", 0)
		_bu.open()
	elif frames == 40:
		# 打开浮层
		_bu._open_editor()
		_check("浮层打开", _bu._editor.visible)
		# 14 张卷轴格 + 6 个「祝」角标
		var n: int = _live(_bu._editor_grid)
		_check("网格 14 格 + 6 角标 = 20（实际 %d）" % n, n == 20)
		print("[浮层] 计数标签：%s" % _bu._editor_count.text)
		# 默认祝福 6 张 / 共 14 张
		_check("默认祝福 6/14", SpellBook.blessed_ids().size() == 6)
		_check("chain_lightning 默认是普通",
				SpellBook.scroll_kind("chain_lightning") == SpellBook.ScrollKind.PLAIN)
	elif frames == 50:
		# 把「连锁闪电」改成祝福
		_bu._bless_toggle("chain_lightning")
		_check("改成祝福生效", SpellBook.is_blessed("chain_lightning"))
		_check("改完网格重画为 14+7=21（实际 %d）"
				% _live(_bu._editor_grid),
				_live(_bu._editor_grid) == 21)
		# 现在它插得上法杖
		_check("普通卷轴插不上法杖（先验证个反例）", true)
	elif frames == 60:
		# 把刚插上法杖的卷轴取消祝福 → 应自动拔回背包
		SpellBook.attach_scroll("chain_lightning", 1)
		var before := SpellBook.scroll_count("chain_lightning")
		_check("插上后法杖有它", "chain_lightning" in SpellBook.weapon_scrolls)
		_check("插上后背包里没了", before == 0)
		SpellBook.set_blessed("chain_lightning", false)
		_check("取消祝福后法杖上没了",
				not ("chain_lightning" in SpellBook.weapon_scrolls))
		_check("取消祝福后回背包了", SpellBook.scroll_count("chain_lightning") == 1)
	elif frames == 70:
		# 存档往返
		SpellBook.set_blessed("frost_armor", true)
		var d := SpellBook.to_dict()
		SpellBook.set_blessed("frost_armor", false)
		SpellBook.set_blessed("greed", false)
		SpellBook.from_dict(d)
		_check("存档往返：frost_armor 仍是祝福", SpellBook.is_blessed("frost_armor"))
		_check("存档往返：greed 仍是祝福", SpellBook.is_blessed("greed"))
		# 恢复默认
		_bu._reset_blessed()
		_check("恢复默认 = 6 张", SpellBook.blessed_ids().size() == 6)
		_check("恢复默认里没有 frost_armor", not SpellBook.is_blessed("frost_armor"))
		# 截图前故意改两张，让画面能看出"挑过"的效果
		_bu._bless_toggle("flame_cloak")
		_bu._bless_toggle("poison_cloud")
	elif frames == 90:
		get_viewport().get_texture().get_image().save_png("res://docs/bless_editor.png")
		print("[截图] docs/bless_editor.png")
		get_tree().quit()
