class_name Progression
extends RefCounted
## 局内成长曲线。
##
## 所有「等级 → 数值」的换算都放这里。施法、HUD、以后的升级三选一
## 都读同一份，免得两边各写一套最后对不上。

## 每多少级涨一次弹幕。
const LEVELS_PER_STEP := 2
## 每涨一次多几发。**必须是偶数**：基础 1 发，加 2 才能保持 1、3、5、7……
const PROJECTILES_PER_STEP := 2
## 上限。铺满一圈之后，再多屏幕上就全是自己的弹了。
const MAX_PROJECTILES := 15


## 这个等级一共涨过几次。
static func steps(level: int) -> int:
	return clampi(level / LEVELS_PER_STEP, 0,
			(MAX_PROJECTILES - 1) / PROJECTILES_PER_STEP)


## 实际打出去的弹丸数。`base` 是法术自己写的数量。
## 1 级 1 发，2 级 3 发，4 级 5 发，6 级 7 发……封顶 15 发。
static func projectile_count(base: int, level: int) -> int:
	return mini(MAX_PROJECTILES, maxi(1, base) + steps(level) * PROJECTILES_PER_STEP)


## 相邻两发之间隔多少弧度。
##
## 施法那边是按「以主角为圆心铺满一圈」排的，所以这里算的是 360° / 发数。
## 只有一发时不铺圈，直接对准目标。
static func ring_step_radians(count: int) -> float:
	if count <= 1:
		return 0.0
	return TAU / float(count)
