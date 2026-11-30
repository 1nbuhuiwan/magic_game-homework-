extends Node
## 临时自检：升级曲线（发数 / 张角 / 相邻间隔）。纯算数，跑完就退。
func _ready() -> void:
	var base := 1
	var prev_count := 0
	var prev_spread := -1.0
	var ok := true
	print("等级  发数   张角     相邻间隔")
	for level in [1, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 24, 30]:
		var n: int = Progression.projectile_count(base, level)
		var spread: float = rad_to_deg(Progression.ring_spread_radians(n))
		var step: float = rad_to_deg(Progression.pellet_step_radians(n))
		print("%4d  %3d发  %6.1f°  %5.1f°" % [level, n, spread, step])
		if n < prev_count or spread < prev_spread - 0.01:
			ok = false
			print("  ^^ 倒退！")
		prev_count = n
		prev_spread = spread
	# 关键性质
	var full := Progression.ring_spread_radians(Progression.RING_FULL_PELLETS)
	print("TEST %s  铺满圈前张角 < 360°" % ["PASS" if
			Progression.ring_spread_radians(13) < TAU else "FAIL"])
	print("TEST %s  第 %d 发接成一整圈" % ["PASS" if is_equal_approx(full, TAU) else "FAIL",
			Progression.RING_FULL_PELLETS])
	print("TEST %s  封顶 %d 发" % ["PASS" if
			Progression.projectile_count(1, 999) == Progression.MAX_PROJECTILES else "FAIL",
			Progression.MAX_PROJECTILES])
	print("TEST %s  曲线一路不倒退" % ["PASS" if ok else "FAIL"])
	# 打印每一发的实际角度（15 发那档，应该正好 -180..180 且中间是 0）
	var n15 := Progression.RING_FULL_PELLETS
	print("15 发时各发角度：%s" % _angles(n15))
	print("3 发时各发角度：%s" % _angles(3))
	print("7 发时各发角度：%s" % _angles(7))
	get_tree().quit()

func _angles(count: int) -> String:
	var step: float = Progression.pellet_step_radians(count)
	var middle := float(count - 1) * 0.5
	var out: Array[String] = []
	for i in count:
		out.append("%.1f" % rad_to_deg(step * (float(i) - middle)))
	return "[%s]" % ", ".join(out)
