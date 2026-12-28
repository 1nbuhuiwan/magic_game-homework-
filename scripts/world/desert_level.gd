extends "res://scripts/world/dimension_level.gd"
## 沙漠关卡：旧地图 + 3 分钟 + 每 30 秒一个机器人精英 + 最后登场的大 BOSS「铁骸巨像」。
##
## 流程（2026-12-20 用户定）：
##   0:00 ~ 3:00   存活：普通小怪照旧刷；第 30/60/90/120/150 秒各出一个机器人精英
##  3:00           小怪和还没打死的精英全部退场，BOSS 登场（phase = BOSS）
##   打死 BOSS      清空：标记通关、场地中央放圣殿入口（phase = CLEARED）
## 地图、主角机制都不动：场景是沙漠旧场（沙地 + 仙人掌），
## 主角是骷髅人原版机制（骨刀 / 骨密度 / 骨龄 / 重生）。
##
## 精英/BOSS 流程、刷怪计时与存档都在父脚本 `dimension_level.gd`；
## 这里只覆盖沙漠的时长、精英数量与强度（污地/火山/冰川用父脚本的 120 秒临时版配置）。

## 关卡时长：3 分钟
const DESERT_TIME := 180.0
## 第 30/60/90/120/150 秒各来一只（第 5 只同时是第 1 种强化版）
const ELITE_COUNT := 5
## 精英强度（2026-12-23 调低一点难度）：第一只 0.85 起，每只 +10% → 0.85 / 0.95 / 1.05 / 1.15 / 1.25
## （原来 1.0 起、每只 +15% → 1.0 ~ 1.6）
const ELITE_BASE_SCALE := 0.85
const ELITE_SCALE_STEP := 0.10


func _ready() -> void:
	survive_time = DESERT_TIME
	time_left = DESERT_TIME
	# 2026-12-23 调低一点沙漠难度：小怪更稀、强度上限更低（原来是 2.2s→0.8s、上限 60、难度强度 ×1.9）
	spawn_interval_start = 2.6
	spawn_interval_end = 1.0
	max_enemies = 45
	difficulty_power_max = 0.65
	elite_count = ELITE_COUNT
	elite_base_scale = ELITE_BASE_SCALE
	elite_scale_step = ELITE_SCALE_STEP
	boss_power_scale = 1.0
	super()
	print("[沙漠] %s：%d 分钟内每 %.0f 秒来一只机器人精英（共 %d 只），之后是 BOSS"
		% [str(Dimensions.current().get("name", "?")), int(DESERT_TIME / 60.0), ELITE_INTERVAL, ELITE_COUNT])
