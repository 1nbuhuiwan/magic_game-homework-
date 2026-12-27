extends Node
## 勇者团队的四个技能。
##
## 键位对应界面上从上到下的四个圆：N 牧师、M 战士、I 勇者、O 魔法师。
## （2026-12-23：原来的 E 键改到 O 键 —— 所有角色通用。）
## 冷却和持续状态都在这里管，HUD 只读状态、不自己算时间。
##
## O 槽：鲨鱼娘 / 骷髅人 / 泥人 / 火焰人 / 冰人是各自的**大招**（`HeroStats.cast_ultimate()`，冷却也由 HeroStats 管）；
## 其余角色仍是交给魔法书系统处理（放出战格里的魔法书 / 法器祝福卷轴），同原来的 E 技能。

const PRIEST := "priest"
const WARRIOR := "warrior"
const HERO := "hero"
const MAGE := "mage"

## 战士的增伤幅度。PlayerEffects.damage_scale() 会来读。
const WARRIOR_DAMAGE_BONUS := 0.5
## 牧师每秒回多少血。
const PRIEST_HEAL_PER_SECOND := 5.0
## 勇者的爆发半径和伤害。
const HERO_RADIUS := 6.5
const HERO_DAMAGE := 45.0

## id -> { action, key, cooldown, duration, _cd, _active, implemented }
var slots: Dictionary = {}


func _ready() -> void:
	_add(PRIEST, "skill_priest", "N", 14.0, 6.0)
	_add(WARRIOR, "skill_warrior", "M", 18.0, 10.0)
	_add(HERO, "skill_hero", "I", 10.0, 0.0)
	# 魔法师：O（原 E）= 有大招的主角的专属大招；其余角色 = 放出战魔法书的法术（法器上插了祝福卷轴就先放卷轴）。
	_add(MAGE, "skill_mage", "O", 0.0, 0.0, true)


func _process(delta: float) -> void:
	for id in slots:
		var slot: Dictionary = slots[id]
		slot["_cd"] = maxf(0.0, slot["_cd"] - delta)
		if slot["_active"] > 0.0:
			slot["_active"] = maxf(0.0, slot["_active"] - delta)
			_tick_effect(id, delta)
		if Input.is_action_just_pressed(slot["action"]):
			activate(id)
	# K：放掉出战格里那张普通卷轴（一次性，手动放）。
	# 和 O 分开键 —— 祝福卷轴是绑在法器上跟着普通攻击走的，不占这个键。
	# 骷髅人这种"有手动近战"的主角优先把 K 拿去挥骨刀，就不放卷轴了。
	if Input.is_action_just_pressed("scroll_cast") and not HeroStats.has_melee():
		SpellBook.release_active_scroll()


func activate(id: String) -> bool:
	var slot: Variant = slots.get(id)
	if slot == null or not slot["implemented"] or slot["_cd"] > 0.0:
		return false
	# 变回凡人的骷髅人交不出手（牧师/战士那种保命的还能用）。
	if id in [HERO, MAGE] and not HeroStats.can_attack():
		return false
	match id:
		PRIEST, WARRIOR:
			slot["_active"] = slot["duration"]
			_skill_fx("heal" if id == PRIEST else "berserk")
		HERO:
			_cast_hero()
		MAGE:
			# 2026-12-23：有大招的主角 O 槽是专属大招（冷却也在 HeroStats 里走）。
			if HeroStats.has_ultimate():
				if not HeroStats.cast_ultimate():
					return false
			elif not SpellBook.cast_active():
				# 其余角色交给魔法书系统：它自己管冷却，也管法器上插着的卷轴。
				return false
	slot["_cd"] = slot["cooldown"]
	return true


func is_active(id: String) -> bool:
	var slot: Variant = slots.get(id)
	return slot != null and slot["_active"] > 0.0


## 生效中还要持续多久。
func active_left(id: String) -> float:
	var slot: Variant = slots.get(id)
	return slot["_active"] if slot != null else 0.0


## HUD 用：0 = 可以放，>0 = 还要等多少秒。
func cooldown_left(id: String) -> float:
	var slot: Variant = slots.get(id)
	return slot["_cd"] if slot != null else 0.0


func is_implemented(id: String) -> bool:
	var slot: Variant = slots.get(id)
	return slot["implemented"] if slot != null else false


func reset() -> void:
	for id in slots:
		slots[id]["_cd"] = 0.0
		slots[id]["_active"] = 0.0


func _tick_effect(id: String, delta: float) -> void:
	if id == PRIEST:
		GameState.heal_player(PRIEST_HEAL_PER_SECOND * delta)


## 勇者：以玩家为中心打一圈。属性用当前加护的，所以也吃属性相克。
func _cast_hero() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var element := Mage.primary_element()
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node3D
		if enemy == null or not enemy.has_method("take_damage"):
			continue
		var offset := enemy.global_position - player.global_position
		if PlayerEffects.swimming:
			offset.z = 0.0
		else:
			offset.y = 0.0
		if offset.length() > HERO_RADIUS:
			continue
		var defender: Variant = enemy.get("element")
		var defender_kind: int = defender if defender != null else -1
		var push := offset.normalized() if offset.length() > 0.001 else Vector3.ZERO
		enemy.take_damage(HERO_DAMAGE * PlayerEffects.zone_damage \
				* PlayerEffects.temple_damage_scale() * Elements.effectiveness(element, defender_kind),
				push, 3.5, Elements.effectiveness_color(element, defender_kind))
	_skill_fx("burst")
	SkillRing.spawn(player.global_position, HERO_RADIUS)
	EventBus.camera_shake_requested.emit(0.35, 0.25)


## 技能演出放在玩家身上（和 SkillRing 的地面圈配合）。
func _skill_fx(id: String) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and player.get_parent() != null:
		SkillFx.spawn(player.get_parent(), player.global_position, id)


func _add(id: String, action: String, key: String, cooldown: float, duration: float,
		implemented: bool = true) -> void:
	slots[id] = {
		"action": action, "key": key, "cooldown": cooldown, "duration": duration,
		"_cd": 0.0, "_active": 0.0, "implemented": implemented,
	}
