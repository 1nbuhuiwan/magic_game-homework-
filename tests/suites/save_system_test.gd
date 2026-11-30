extends Node
## 存档契约：SaveSystem 的公开接口 + 各个 from_dict/to_dict 的往返。
##
## 为什么值得一条测试：存档是唯一"跨局"的状态。写坏了玩家丢进度、读坏了玩家乱跳关卡，
## 而且这两件事都只有真玩到那一步才会发现。这里只打 SaveSystem 的公开接缝
## （save_game / load_game / has_save / checkpoint_level / delete_save），
## 不碰它内部拼 JSON 的细节。
##
## 封闭性：只用 user://save_slot_01.json（runner 每个套件前会清掉、跑完会还原玩家自己的存档）。

var _fails := 0
var _fail_reason := ""


func _ready() -> void:
	var last_failed := [""]
	SaveSystem.load_failed.connect(func(reason: String): last_failed[0] = reason)

	# 0) 没有存档时：读档必须失败，而且给出原因
	SaveSystem.delete_save()
	_check(not SaveSystem.has_save(), "一开始没有存档")
	_check(not SaveSystem.load_game(), "没有存档时读档返回 false")
	_check(last_failed[0] != "", "读档失败会给出原因（%s）" % last_failed[0])
	_check(SaveSystem.checkpoint_level() == -1, "没有存档时 checkpoint_level 返回 -1")

	# 1) 摆一个已知状态，然后存
	Dimensions.select("desert")
	GameState.level = 7
	GameState.xp = 123.0
	GameState.health = 42.0
	GameState.mana = 11.0
	GameState.kills = 9
	GameState.set_flag("见过长老", true)
	_check(SaveSystem.save_game() == OK, "存档写入成功")
	_check(SaveSystem.has_save(), "写完 has_save 为真")
	_check(FileAccess.file_exists(SaveSystem.save_path()), "存档文件真的在磁盘上")

	# 2) 把状态改乱，再读回来
	Dimensions.select("forest")
	GameState.level = 1
	GameState.xp = 0.0
	GameState.health = 100.0
	GameState.mana = 50.0
	GameState.kills = 0
	GameState.set_flag("见过长老", false)

	_check(SaveSystem.load_game(), "读档成功")
	_check(Dimensions.current_id == "desert", "维度读回来了（现在 %s）" % Dimensions.current_id)
	_check(GameState.level == 7, "等级读回来了（现在 %d）" % GameState.level)
	_check(is_equal_approx(GameState.xp, 123.0), "经验读回来了（现在 %.1f）" % GameState.xp)
	_check(is_equal_approx(GameState.health, 42.0), "血量读回来了（现在 %.1f）" % GameState.health)
	_check(is_equal_approx(GameState.mana, 11.0), "法力读回来了（现在 %.1f）" % GameState.mana)
	_check(GameState.kills == 9, "击杀数读回来了（现在 %d）" % GameState.kills)
	_check(GameState.has_flag("见过长老"), "剧情开关读回来了")
	_check(SaveSystem.checkpoint_level() == 7, "checkpoint_level 和存档一致（%d）" % SaveSystem.checkpoint_level())

	# 3) 存档坏了要"失败但不崩"
	SaveSystem.delete_save()
	var f := FileAccess.open(SaveSystem.save_path(), FileAccess.WRITE)
	f.store_string("{ 这不是合法 JSON")
	f.close()
	last_failed[0] = ""
	_check(not SaveSystem.load_game(), "坏存档读档返回 false")
	_check(last_failed[0] != "", "坏存档会说明原因（%s）" % last_failed[0])

	# 4) 版本不一致也要拦住
	f = FileAccess.open(SaveSystem.save_path(), FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 999, "state": {}, "dimension": {}}))
	f.close()
	last_failed[0] = ""
	_check(not SaveSystem.load_game(), "版本不匹配的存档读不进来")
	_check(last_failed[0].contains("版本"), "版本不匹配的报错提到版本（%s）" % last_failed[0])

	# 5) 删档
	SaveSystem.delete_save()
	_check(not SaveSystem.has_save(), "删档之后 has_save 为假")

	print("PROBE DONE fails=" + str(_fails))
	get_tree().quit()


func _check(ok: bool, label: String) -> void:
	print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
	if not ok:
		_fails += 1
