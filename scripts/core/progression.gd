class_name Progression
extends RefCounted
## 局内成长曲线。
##
## 所有「等级 → 数值」的换算都放这里。施法、HUD、以后的升级三选一
## 都读同一份，免得两边各写一套最后对不上。

## 每多少级多发一颗弹丸。
const LEVELS_PER_EXTRA_PROJECTILE := 2
## 最多多发几颗。不封顶的话，等级一高就变成一堵墙，屏幕和性能都受不了。
const MAX_EXTRA_PROJECTILES := 8
## 每多一颗弹丸，扇形再张开多少度。
##
## 光加数量不加角度，只是弹幕变密；加了角度才是"散弹枪"——
## 单发打得散，但一片怪一起挨。两条曲线要一起来。
const EXTRA_SPREAD_PER_PROJECTILE := 7.0


## 这个等级比 1 级多打几发。
static func extra_projectiles(level: int) -> int:
	return clampi(level / LEVELS_PER_EXTRA_PROJECTILE, 0, MAX_EXTRA_PROJECTILES)


## 实际打出去的弹丸数。`base` 是法术自己写的数量。
static func projectile_count(base: int, level: int) -> int:
	return maxi(1, base) + extra_projectiles(level)


## 扇形总张角（度）。基础张角 + 多出来的弹丸撑开的角度。
static func spread_degrees(base_degrees: float, level: int) -> float:
	return base_degrees + EXTRA_SPREAD_PER_PROJECTILE * float(extra_projectiles(level))
