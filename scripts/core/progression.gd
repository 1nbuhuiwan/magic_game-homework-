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
## 上限。**比以前高**：以前铺满一圈就封顶了，现在铺满之后还要继续加，
## 圈才会越来越密（见下面的 RING_FULL_PELLETS）。
const MAX_PROJECTILES := 21

## 铺满一整圈需要几发。**在这之前打出去的是"扇形"，之后才是"更密的圈"。**
const RING_FULL_PELLETS := 15
## 最窄那档扇形的总张角（3 发时）。从这儿一路张到 360°。
const FAN_MIN_DEGREES := 65.0


## 这个等级一共涨过几次。
static func steps(level: int) -> int:
	return clampi(level / LEVELS_PER_STEP, 0,
			(MAX_PROJECTILES - 1) / PROJECTILES_PER_STEP)


## 实际打出去的弹丸数。`base` 是法术自己写的数量。
## 1 级 1 发，2 级 3 发，4 级 5 发，6 级 7 发……封顶 21 发。
static func projectile_count(base: int, level: int) -> int:
	return mini(MAX_PROJECTILES, maxi(1, base) + steps(level) * PROJECTILES_PER_STEP)


## 弹速成长：1 级用资源里的基础值，之后每级 +5%，封顶 34。
## 太快会让弹道太直、命中反馈变短；弹体已经用 shape cast 防穿透，这里仍设上限。
const PROJECTILE_SPEED_GAIN := 0.05
const MAX_PROJECTILE_SPEED := 34.0


static func projectile_speed(base: float, level: int) -> float:
	return minf(base * (1.0 + PROJECTILE_SPEED_GAIN * float(maxi(1, level) - 1)),
			MAX_PROJECTILE_SPEED)


## 这些弹丸一共铺开多少弧度（**总张角**）。
##
## 升级不是一开始就围成一圈，而是**从一束扇形慢慢张开**：
## 3 发只有 65°，越升越宽，到 RING_FULL_PELLETS 发时正好接成一整圈；
## 再往上加发数就只是"圈更密"，张角不再变大。
static func ring_spread_radians(count: int) -> float:
	if count <= 1:
		return 0.0
	if count >= RING_FULL_PELLETS:
		return TAU
	var t := clampf(float(count - 3) / float(RING_FULL_PELLETS - 3), 0.0, 1.0)
	return deg_to_rad(lerpf(FAN_MIN_DEGREES, 360.0, t))


## 相邻两发之间隔多少弧度。
##
## 还没接成圈时，按 (发数 - 1) 等分张角 —— 这样发数永远是奇数，
## **最中间那一发正好落在瞄准方向上**。
## 已经成圈之后按发数等分：再按 (发数 - 1) 分的话，首尾两发会在正后方叠在一起。
static func pellet_step_radians(count: int) -> float:
	if count <= 1:
		return 0.0
	var spread := ring_spread_radians(count)
	if spread >= TAU:
		return TAU / float(count)
	return spread / float(count - 1)
