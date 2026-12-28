extends Node
## 一局游戏内的运行时数据：等级、血量、法力、剧情开关。
##
## 这里只管内存里的状态，落盘交给 SaveSystem。
## 真要做多角色时，把这份数据按角色拆成 Resource 就行。

const XP_BASE := 10.0
const XP_GROWTH := 1.35

var level: int = 1
var xp: float = 0.0
var xp_to_next: float = XP_BASE

var max_health: float = 100.0
var health: float = 100.0
var max_mana: float = 50.0
var mana: float = 50.0
var mana_regen: float = 6.0

## 剧情开关。任务进度、对话分支、开过的门都记在这里，键名自己定。
var story_flags: Dictionary = {}
## 闪避/处决的无敌帧。为 true 时免疫一切伤害。
var invulnerable: bool = false
## 这一局是不是已经倒下了。倒下之后不再吃任何伤害，等结算界面处理。
var dead: bool = false
## 剧情用：被打晕。和死亡不一样 —— 不掉血、不走结算，只是交不出操作。
## 设置之后玩家免疫一切伤害，免得"被剧情打晕"变成"被剧情打死"。
var unconscious: bool = false
## 这一局杀了多少只。结算界面要用。
var kills: int = 0
## 森林地图的随机种子：0 = 还没生成过（进关卡时摇一个）。存进存档，
## 读档/死亡重开用同一个种子 → 同一张地图。
var map_seed: int = 0


func _ready() -> void:
	EventBus.enemy_died.connect(_on_enemy_died)


func _process(delta: float) -> void:
	_restore_mana(delta)


## 进关卡时调这个：**只清单局状态，等级和经验留着**。
##
## 等级是「角色成长」，跨关累积；进小镇会把它写进存档点。
## 所以这里绝不能把 level / xp 清掉 —— 清了就变成每关从头，
## 玩家在关卡里升的级一进下一关就没了。
func reset_run() -> void:
	health = max_health
	mana = max_mana
	dead = false
	unconscious = false
	kills = 0
	# story_flags 是跨关的剧情进度，也不清
	_emit_all()


## 真正从头开始（在维度界面选了维度 = 新游戏）。存档点也一并作废。
func reset_all() -> void:
	level = 1
	xp = 0.0
	xp_to_next = XP_BASE
	story_flags.clear()
	# 新开一局 → 换一张森林地图（读档时 from_dict 会把种子还原）
	map_seed = 0
	reset_run()
	# 兄弟单例的跨局状态也要清：上一局撕卷轴攒的永久加成、星级、
	# 状态效果、技能冷却，都不该带进新游戏（审查 M3）。
	SpellBook.reset()
	Statuses.reset()
	Skills.reset()


func add_xp(amount: float) -> void:
	if amount <= 0.0:
		return
	xp += amount * (1.0 + SpellBook.bonus("xp"))
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = XP_BASE * pow(XP_GROWTH, level - 1)
		EventBus.player_leveled_up.emit(level)
	EventBus.player_xp_changed.emit(xp, xp_to_next)


func spend_mana(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if mana < amount:
		return false
	mana -= amount
	EventBus.player_mana_changed.emit(mana, max_mana)
	return true


func damage_player(amount: float) -> void:
	if amount <= 0.0 or health <= 0.0 or invulnerable or dead or unconscious:
		return
	# ⚠️ 圣殿减伤在 PlayerEffects.damage_taken_scale() 里已经乘过一次，
	# 这里不能再乘（审查 S8：污地 -12% 会被算成约 -22.6%）。
	# 维度主角可以先用「自己的资源」扛一刀（泥人的泥量）：扣完剩下的才落到血上。
	amount = HeroStats.absorb_damage(amount)
	if amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	EventBus.player_health_changed.emit(health, max_health)
	EventBus.player_damaged.emit(amount)
	if health <= 0.0:
		_on_player_down()


func heal_player(amount: float) -> void:
	if amount <= 0.0 or dead:
		return
	health = minf(max_health, health + amount)
	EventBus.player_health_changed.emit(health, max_health)


func set_flag(key: String, value: Variant = true) -> void:
	story_flags[key] = value


func get_flag(key: String, default: Variant = false) -> Variant:
	return story_flags.get(key, default)


func has_flag(key: String) -> bool:
	return bool(story_flags.get(key, false))


## 有效最大生命（算上魔法书加成）。
func effective_max_health() -> float:
	return max_health * (1.0 + SpellBook.bonus("health"))


func _restore_mana(delta: float) -> void:
	if mana >= max_mana:
		return
	mana = minf(max_mana, mana + mana_regen * (1.0 + SpellBook.bonus("mana")) * delta)
	EventBus.player_mana_changed.emit(mana, max_mana)


func _on_player_down() -> void:
	dead = true
	EventBus.player_died.emit()


func _on_enemy_died(_enemy: Node3D, _at: Vector3) -> void:
	kills += 1


func to_dict() -> Dictionary:
	return {
		"level": level,
		"xp": xp,
		"xp_to_next": xp_to_next,
		"health": health,
		"mana": mana,
		"kills": kills,
		"story_flags": story_flags.duplicate(true),
		"map_seed": map_seed,
	}


func from_dict(data: Dictionary) -> void:
	level = int(data.get("level", 1))
	xp = float(data.get("xp", 0.0))
	xp_to_next = float(data.get("xp_to_next", XP_BASE))
	health = float(data.get("health", max_health))
	mana = float(data.get("mana", max_mana))
	kills = int(data.get("kills", 0))
	dead = false
	story_flags = (data.get("story_flags", {}) as Dictionary).duplicate(true)
	map_seed = int(data.get("map_seed", 0))
	_emit_all()


func _emit_all() -> void:
	EventBus.player_health_changed.emit(health, max_health)
	EventBus.player_mana_changed.emit(mana, max_mana)
	EventBus.player_xp_changed.emit(xp, xp_to_next)
