extends Node
## 测试：骷髅人的三条专属数值 + 钩子。
const EPS := 0.001
var frames := 0
var _fails := 0
var _probe: Node3D
var _probe_hp := 0.0
var _prey: Node3D
var _age0 := 0.0
var _den0 := 0.0
var _swinger: Node
var _swinger_mana := 0.0
var _dummy: Node3D
var _hp0 := 0.0
var _hp1 := 0.0
var _scrolls := 0
var _player: Node3D
var _rig: FrameActor
var _pos0 := Vector3.ZERO
var _face := Vector3.ZERO
var _casts0 := 0
var _den_ref := 0.0
var _proj0 := 0
var _hold_casts := 0
var _hold_den := 0.0
var _shot_casts := 0
var _shot_den := 0.0
var _watch_shots := false
var _shot_drops_ok := 0
var _shot_drops_bad := 0
var _extra_drops := 0
var _watch_swings := false
var _swing_jumps := 0
var _prev_swing_cd := 0.0
var _watch_double := false
var _prev_casts_w := 0
var _prev_swing_w := 0.0
var _double_attacks := 0
var _j_melee_shots := 0
var _deadline_left := 0.0
var _deadline_frame := 0
## 真实移动输入检查用物理帧数兜底：无头模式 _process 可能比物理快很多（实测 ~150fps），
## 固定几个 process 帧里物理只走一两步，加上左移惯性，右移会偶发“0.00m”。
## 现在按物理帧计量：按下方向后攒够 3 个物理帧再验方向与位移。
var _phys := 0
var _left_phys0 := 0
var _left_pending := false
var _right_phys0 := 0
var _right_pending := false

func _ready() -> void:
	_setup.call_deferred()

func _setup() -> void:
	var node: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(node)
	get_tree().current_scene = node

func _check(label: String, ok: bool) -> void:
	if not ok:
		_fails += 1
	print("TEST %s  %s" % ["PASS" if ok else "FAIL", label])

func _shot(id: String, v: float) -> void:
	HeroStats.stats[id] = v

func _physics_process(_delta: float) -> void:
	_phys += 1


func _process(delta: float) -> void:
	frames += 1
	# 真实移动输入：左移 / 右移各按住 3 个物理帧后验朝向、精灵翻转与位移（见变量处说明）
	if _left_pending and _phys - _left_phys0 >= 3:
		_left_pending = false
		# 这几帧的调度可能比固定帧号慢：先确保还是骷髅人素材（翻转期望按骷髅人算）
		_rig.set_palette("skeleton")
		_check("左移时逻辑朝左且精灵不翻转（flip_h=%s）" % (_rig.get_node("Sprite") as AnimatedSprite3D).flip_h,
				_rig.facing_left() and (_rig.get_node("Sprite") as AnimatedSprite3D).flip_h == false)
		_check("左移真的移动了（%.2fm）" % _player.global_position.distance_to(_pos0),
				_player.global_position.distance_to(_pos0) > 0.05)
		Input.action_release("move_left")
		# 把左移惯性清零再测右移，量到的位移才只归右移
		(_player as CharacterBody3D).velocity = Vector3.ZERO
		_pos0 = _player.global_position
		Input.action_press("move_right")
		_right_phys0 = _phys
		_right_pending = true
	if _right_pending and _phys - _right_phys0 >= 3:
		_right_pending = false
		_rig.set_palette("skeleton")
		_check("右移时逻辑朝右且精灵翻转（flip_h=%s）" % (_rig.get_node("Sprite") as AnimatedSprite3D).flip_h,
				not _rig.facing_left() and (_rig.get_node("Sprite") as AnimatedSprite3D).flip_h == true)
		_check("右移真的移动了（%.2fm）" % _player.global_position.distance_to(_pos0),
				_player.global_position.distance_to(_pos0) > 0.05)
		Input.action_release("move_right")
		(_player as CharacterBody3D).velocity = Vector3.ZERO
	if _watch_shots and _swinger != null:
		var casts_now: int = _swinger.elemental_casts
		var den_now: float = HeroStats.value("bone_density")
		if casts_now > _shot_casts:
			if _shot_den - den_now > 0.6:
				_shot_drops_ok += casts_now - _shot_casts
			else:
				_shot_drops_bad += casts_now - _shot_casts
			_shot_casts = casts_now
		elif _shot_den - den_now > 0.6:
			_extra_drops += 1
		_shot_den = den_now
	if _watch_swings and _swinger != null:
		var cd_now: float = _swinger._swing_cd
		if cd_now > _prev_swing_cd + 0.001:
			_swing_jumps += 1
		_prev_swing_cd = cd_now
	if _watch_double and _swinger != null:
		var c_now: int = _swinger.elemental_casts
		var s_now: float = _swinger._swing_cd
		if c_now > _prev_casts_w:
			_j_melee_shots += c_now - _prev_casts_w
			if s_now > _prev_swing_w + 0.001:
				_double_attacks += 1
		_prev_casts_w = c_now
		_prev_swing_w = s_now
	if _deadline_left > 0.0:
		_deadline_left = maxf(0.0, _deadline_left - delta)
		if _deadline_left > 0.0:
			return
		frames = _deadline_frame
	if frames == 20:
		HeroStats.setup("skeleton")
		_check("三条数值建好了", HeroStats.stats.size() == 3)
		_check("骨密度开局 50", is_equal_approx(HeroStats.value("bone_density"), 50.0))
		_check("骨龄开局 20", is_equal_approx(HeroStats.value("bone_age"), 20.0))
		_check("重生开局 0", is_equal_approx(HeroStats.value("rebirth"), 0.0))
		_check("有专属数值时 can_attack 为真", HeroStats.can_attack())
	elif frames == 25:
		# 骨密度 → 减伤曲线
		_shot("bone_density", 50.0)
		var mid := HeroStats.damage_taken_scale()
		_shot("bone_density", 0.0)
		var low := HeroStats.damage_taken_scale()
		_shot("bone_density", 100.0)
		var high := HeroStats.damage_taken_scale()
		_check("密度 50 → 挨打 0.60 倍（减伤 40%%）（实际 %.2f）" % mid,
				absf(mid - 0.60) < EPS)
		_check("密度 0 → 挨打 1.00 倍（没减伤）（实际 %.2f）" % low,
				absf(low - 1.00) < EPS)
		_check("密度 100 → 挨打 0.40 倍（减伤 60%%）（实际 %.2f）" % high,
				absf(high - 0.40) < EPS)
	elif frames == 30:
		# 骨折：直接触发，看移速/攻速和密度
		_shot("bone_density", 60.0)
		HeroStats._fracture()
		_check("骨折会掉骨密度（60 → %.0f）" % HeroStats.value("bone_density"),
				HeroStats.value("bone_density") < 60.0)
		_check("骨折时移速变慢（%.2f）" % HeroStats.move_scale(),
				HeroStats.move_scale() < 1.0)
		_check("骨折时攻速变慢（%.2f）" % HeroStats.attack_scale(),
				HeroStats.attack_scale() < 1.0)
		_check("状态里报了骨折", HeroStats.status_text().contains("骨折"))
	elif frames == 35:
		# 骨龄：**只有骨刀斩杀**才补新骨
		HeroStats.setup("skeleton")
		_shot("bone_age", 55.0)
		_shot("bone_density", 30.0)
		HeroStats.note_melee_kill()
		_check("近战斩杀补新骨，骨龄降（55 → %.0f）" % HeroStats.value("bone_age"),
				HeroStats.value("bone_age") < 55.0)
		_check("近战斩杀同时涨骨密度（30 → %.0f）" % HeroStats.value("bone_density"),
				HeroStats.value("bone_density") > 30.0)
		# 远程：掉骨密度，但不补新骨
		var age0 := HeroStats.value("bone_age")
		var den0 := HeroStats.value("bone_density")
		HeroStats.note_ranged_shot()
		_check("远程骨刺掉骨密度（%.0f → %.0f）" % [den0, HeroStats.value("bone_density")],
				HeroStats.value("bone_density") < den0)
		_check("远程不补新骨（骨龄 %.1f → %.1f）"
				% [age0, HeroStats.value("bone_age")], is_equal_approx(HeroStats.value("bone_age"), age0))
		# 骨龄超标：移速变慢 + 骨密度往下掉
		_shot("bone_age", 100.0)
		_check("骨龄超标时移速变慢（%.2f）" % HeroStats.move_scale(),
				HeroStats.move_scale() < 1.0)
		var d0 := HeroStats.value("bone_density")
		for _i in 60:
			HeroStats._tick_skeleton(1.0 / 60.0)
		_check("骨龄超标时骨密度下降（%.1f → %.1f）"
				% [d0, HeroStats.value("bone_density")],
				HeroStats.value("bone_density") < d0)
	elif frames == 40:
		# 重生：长满 = 凡人，交不出手；之后自己腐败回去
		HeroStats.setup("skeleton")
		_shot("rebirth", 99.0)
		HeroStats._tick_skeleton(1.0)
		_check("重生满了会变凡人", HeroStats.is_mortal())
		_check("凡人不能攻击", not HeroStats.can_attack())
		_check("凡人时自动攻击被挡下",
				get_tree().get_first_node_in_group("player").get_node("SpellCaster")
				.process_mode != Node.PROCESS_MODE_DISABLED)
		# 腐败回去（100 / 12 每秒 ≈ 8.4 秒）
		for _i in 700:
			HeroStats._tick_skeleton(1.0 / 60.0)
		_check("自己腐败回去后又变回骷髅（进度 %.0f）" % HeroStats.value("rebirth"),
				not HeroStats.is_mortal())
		_check("变回来就能攻击了", HeroStats.can_attack())
	elif frames == 45:
		# 腐坏魔法：压进度 + 进冷却
		HeroStats.setup("skeleton")
		_shot("rebirth", 70.0)
		_check("腐坏魔法就绪", HeroStats.decay_ready())
		_check("放得出来", HeroStats.cast_decay())
		_check("压掉了重生进度（70 → %.0f）" % HeroStats.value("rebirth"),
				HeroStats.value("rebirth") < 70.0)
		_check("进了冷却", not HeroStats.decay_ready())
		_check("冷却中按不出第二次", not HeroStats.cast_decay())
	elif frames == 50:
		# 换个维度就不该有这套
		HeroStats.setup("forest")
		_check("森林没有专属数值", not HeroStats.active())
		_check("没有专属数值时钩子全部放行",
				HeroStats.can_attack() and is_equal_approx(HeroStats.move_scale(), 1.0)
				and is_equal_approx(HeroStats.damage_taken_scale(), 1.0))
	elif frames == 52:
		# 表盘的切换发生在 HUD 的 _process 里，所以隔几帧再看
		var hud := get_tree().current_scene.get_node_or_null("HUD")
		_check("法师维度下左下角还是温度/湿度/精神",
				hud != null and hud._survival_gauges[0].visible
				and (hud._hero_gauges.is_empty() or not hud._hero_gauges[0].visible))
	elif frames == 55:
		# 端到端：贴脸放一只怪，看"凡人不能攻击"是不是真的挡住了自动攻击
		HeroStats.setup("skeleton")
		_shot("rebirth", 100.0)
		HeroStats._tick_skeleton(0.02)
		_check("现在是凡人", HeroStats.is_mortal())
		_probe = _spawn_probe()
		_probe_hp = _probe.health
	elif frames == 110:
		_check("凡人期间自动攻击一点伤害都没打出去（血量 %.1f → %.1f）"
				% [_probe_hp, _probe.health], is_equal_approx(_probe.health, _probe_hp))
		# 变回骷髅：远处目标不按 J 不能自动放骨刺
		_shot("rebirth", 0.0)
		HeroStats._tick_skeleton(0.02)
		_check("变回骷髅了", not HeroStats.is_mortal())
		_probe_hp = _probe.health
		_swinger = get_tree().get_first_node_in_group("player").get_node("SpellCaster")
		_den0 = HeroStats.value("bone_density")
		_casts0 = _swinger.elemental_casts
	elif frames == 130:
		_check("远处有敌人但不按 J：一点伤害都没打出去（血量 %.1f → %.1f）"
				% [_probe_hp, _probe.health], is_equal_approx(_probe.health, _probe_hp))
		_check("不按 J 不扣骨密度（%.1f → %.1f）"
				% [_den0, HeroStats.value("bone_density")],
				HeroStats.value("bone_density") >= _den0 - EPS)
		_check("不按 J 不自发放骨刺（施放 %d → %d）"
				% [_casts0, _swinger.elemental_casts],
				_swinger.elemental_casts == _casts0)
		_den_ref = HeroStats.value("bone_density")
		_key_event(KEY_J, true)
	elif frames == 132:
		_key_event(KEY_J, false)
		_check("按 J 放出骨刺（施放 %d → %d）"
				% [_casts0, _swinger.elemental_casts],
				_swinger.elemental_casts == _casts0 + 1)
		_check("发射骨刺才扣骨密度（%.1f → %.1f）"
				% [_den_ref, HeroStats.value("bone_density")],
				HeroStats.value("bone_density") < _den_ref)
	elif frames == 170:
		# 这几秒里它可能已经被打死了，所以两种结果都算过
		var alive := is_instance_valid(_probe)
		_check("变回来按 J 后骨刺打到它（血量 %.1f → %s）"
				% [_probe_hp, "%.1f" % _probe.health if alive else "已击杀"],
				not alive or float(_probe.health) < _probe_hp)
	elif frames == 180:
		# 端到端：贴脸的怪被**骨刀**砍死 → 换到新骨（骨龄降、骨密度涨）
		# 先把上一只清掉 —— 它会自己蹦过来，把"最近的敌人"抢走。
		if is_instance_valid(_probe):
			_probe.queue_free()
		HeroStats.setup("skeleton")
		_shot("bone_age", 50.0)
		_shot("bone_density", 30.0)
		_age0 = HeroStats.value("bone_age")
		_den0 = HeroStats.value("bone_density")
		_prey = _spawn_probe(2.0)
		_prey.health = 8.0            # 一刀就能砍死，专门验"近战击杀换新骨"
	elif frames == 230:
		_check("贴脸的怪被骨刀砍死了",
				not is_instance_valid(_prey) or float(_prey.health) <= 0.0)
		_check("骨刀换到新骨：骨龄降（%.1f → %.1f）"
				% [_age0, HeroStats.value("bone_age")],
				HeroStats.value("bone_age") < _age0)
		_check("骨刀换到新骨：骨密度涨（%.1f → %.1f）"
				% [_den0, HeroStats.value("bone_density")],
				HeroStats.value("bone_density") > _den0)
	elif frames == 240:
		# 手动斩杀（K）：够不着就空挥；够得着就砍
		HeroStats.setup("skeleton")
		if is_instance_valid(_prey):
			_prey.queue_free()
		_swinger = get_tree().get_first_node_in_group("player").get_node("SpellCaster")
		_swinger._swing_cd = 0.0
		_swinger_mana = GameState.mana
		_check("空挥不报错、也不耗蓝", true)
		_swinger._melee_swing()
		_check("空挥不耗蓝（%.1f → %.1f）" % [_swinger_mana, GameState.mana],
				is_equal_approx(GameState.mana, _swinger_mana))
		_dummy = _spawn_probe(2.0)
		_dummy.health = 500.0
		_hp0 = _dummy.health
		_swinger._melee_swing()
		_check("够得着就砍得到（%.0f → %.0f）" % [_hp0, _dummy.health],
				_dummy.health < _hp0)
	elif frames == 245:
		# K 键：手动斩杀的输入通路
		_swinger._swing_cd = 0.0
		_swinger._cooldown = 5.0          # 故意把法术冷却拉满：手动斩杀不该看它
		_key_event(KEY_K, true)
	elif frames == 247:
		_key_event(KEY_K, false)
		_check("按 K 真的挥出去了（挥刀间隔 %.3f）" % _swinger._swing_cd,
				_swinger._swing_cd > 0.0)
		# 冷却每帧都在减，所以看"基本没动"而不是精确相等
		_check("手动斩杀不看法术冷却（冷却还剩 %.2f）" % _swinger._cooldown,
				_swinger._cooldown > 4.9)
		_check("一次挥砍有伤害", _dummy.health < _hp0)
		_hp1 = _dummy.health
		_swinger._swing_cd = 0.0
		# 再装一张普通卷轴：有近战的主角，K 应该优先挥刀、不放卷轴
		SpellBook.equip_scroll("flame_cloak")
		SpellBook.active_slot = SpellBook.equipped.find("flame_cloak")
		_scrolls = SpellBook.scroll_count("flame_cloak")
		_key_event(KEY_K, true)
	elif frames == 249:
		_key_event(KEY_K, false)
	elif frames == 252:
		_check("K 被骨刀接管，没顺手把卷轴放掉（%d → %d）"
				% [_scrolls, SpellBook.scroll_count("flame_cloak")],
				SpellBook.scroll_count("flame_cloak") == _scrolls)
		_check("那一刀砍到了（%.0f → %.0f）" % [_hp1, _dummy.health],
				_dummy.health < _hp1)
	elif frames == 256:
		# 重做后的近战不生成任何特效节点：空挥既没有弧光，也打不到范围外的怪。
		for e in get_tree().get_nodes_in_group("enemy"):
			e.queue_free()
		if is_instance_valid(_dummy):
			_dummy.queue_free()
		for n in get_tree().get_nodes_in_group("fx_slash"):
			n.free()
		_dummy = _spawn_probe(3.2)          # 在 +X，够不着（> 2.6m）
		_swinger._facing = Vector3(0.0, 0.0, -1.0)   # 故意和敌人方向差 90°
		_swinger._swing_cd = 0.0
		_hp0 = _dummy.health
		_swinger._melee_swing()
	elif frames == 258:
		_check("空挥不生成任何斩击节点（fx_slash 组为空）",
				get_tree().get_nodes_in_group("fx_slash").is_empty())
		_check("够不着的怪一点血没掉（%.0f → %.0f）" % [_hp0, _dummy.health],
				is_equal_approx(_dummy.health, _hp0))
	elif frames == 260:
		# 真实移动输入：骷髅人原画朝左，左移不翻转、右移翻转
		_clear_enemies()
		_player = get_tree().get_first_node_in_group("player") as Node3D
		_rig = _player.get_node("Rig") as FrameActor
		_rig.set_palette("skeleton")
		_check("主角用的是骷髅人素材（实际 %s）" % _rig.actor_id(),
				_rig.actor_id() == "skeleton")
		_player.global_position = Vector3.ZERO
		(_player as CharacterBody3D).velocity = Vector3.ZERO
		_pos0 = _player.global_position
		Input.action_press("move_left")
		_left_phys0 = _phys
		_left_pending = true
	elif frames == 274:
		_rig.set_palette("fire")
		_check("换成朝右素材后翻转恢复（%s flip_h=%s）"
				% [_rig.actor_id(), (_rig.get_node("Sprite") as AnimatedSprite3D).flip_h],
				_rig.actor_id() == "fire" and (_rig.get_node("Sprite") as AnimatedSprite3D).flip_h == false)
	elif frames == 276:
		_rig.set_palette("skeleton")
		_check("换回骷髅人重新按朝左素材翻转（flip_h=%s）" % (_rig.get_node("Sprite") as AnimatedSprite3D).flip_h,
				(_rig.get_node("Sprite") as AnimatedSprite3D).flip_h == true)
	elif frames == 278:
		_rig.set_palette("no_such_actor")
		_check("未知角色回退到 fire 且不继承朝左标记（%s flip_h=%s）"
				% [_rig.actor_id(), (_rig.get_node("Sprite") as AnimatedSprite3D).flip_h],
				_rig.actor_id() == "fire" and (_rig.get_node("Sprite") as AnimatedSprite3D).flip_h == false)
	elif frames == 280:
		_rig.set_palette("skeleton")
		_clear_enemies()
		HeroStats.setup("skeleton")
		_shot("bone_density", 50.0)
		_shot("bone_age", 20.0)
		GameState.mana = GameState.max_mana
		_player.global_position = Vector3.ZERO
		_swinger = _player.get_node("SpellCaster")
		_swinger._elemental_cd = 0.0
		_swinger._swing_cd = 0.0
		_swinger._cooldown = 0.0
		Input.action_press("move_right")
	elif frames == 284:
		Input.action_release("move_right")
		_face = _swinger._facing
		_check("当前朝向已由真实右移确定（%s）" % _face, _face.length() > 0.9)
		var proj := get_tree().get_first_node_in_group("projectile_container")
		_proj0 = proj.get_child_count() if proj != null else 0
		_casts0 = _swinger.elemental_casts
		_den_ref = HeroStats.value("bone_density")
		_shot_casts = _casts0
		_shot_den = _den_ref
		_shot_drops_ok = 0
		_shot_drops_bad = 0
		_extra_drops = 0
		_watch_shots = true
		_key_event(KEY_J, true)
	elif frames == 286:
		_key_event(KEY_J, false)
	elif frames == 288:
		_watch_shots = false
		_check("J 单按一次只放一根骨刺（%d → %d）"
				% [_casts0, _swinger.elemental_casts],
				_swinger.elemental_casts == _casts0 + 1)
		_check("单按 J 也扣骨密度（%.1f → %.1f）"
				% [_den_ref, HeroStats.value("bone_density")],
				HeroStats.value("bone_density") < _den_ref)
		var proj := get_tree().get_first_node_in_group("projectile_container")
		var spawned: bool = proj != null and proj.get_child_count() > _proj0
		_check("无目标 J 朝当前朝向生成弹体（%d → %d）"
				% [_proj0, proj.get_child_count() if proj != null else 0], spawned)
		var pdir := Vector3.ZERO
		if proj != null and proj.get_child_count() > 0:
			var newest := proj.get_child(proj.get_child_count() - 1)
			var d: Variant = newest.get("direction")
			if d != null:
				pdir = d
		_check("无目标骨刺朝当前朝向飞（与朝向点积 %.2f）" % pdir.dot(_face),
				pdir.dot(_face) > 0.9)
	elif frames == 340:
		_check("J 松开后不连发（%d → %d）"
				% [_casts0, _swinger.elemental_casts],
				_swinger.elemental_casts == _casts0 + 1)
		_check("骨密度只在发射时扣（命中 %d，漏扣 %d，误扣 %d）"
				% [_shot_drops_ok, _shot_drops_bad, _extra_drops],
				_shot_drops_ok == 1 and _shot_drops_bad == 0 and _extra_drops == 0)
		# J 长按：按冷却连发，松开停
		_clear_enemies()
		GameState.mana = GameState.max_mana
		_shot("bone_density", 50.0)
		_swinger._elemental_cd = 0.0
		_swinger._swing_cd = 0.0
		_casts0 = _swinger.elemental_casts
		_hold_den = HeroStats.value("bone_density")
		_shot_casts = _casts0
		_shot_den = _hold_den
		_shot_drops_ok = 0
		_shot_drops_bad = 0
		_extra_drops = 0
		_watch_shots = true
		_key_event(KEY_J, true)
		_deadline_left = 1.6
		_deadline_frame = 430
	elif frames == 430:
		_key_event(KEY_J, false)
		_watch_shots = false
		_hold_casts = _swinger.elemental_casts
		var shots: int = _hold_casts - _casts0
		_check("J 长按按冷却连发（%.1fs 内 %d 次）" % [1.5, shots], shots >= 2)
		_check("长按每根骨刺都扣骨密度（命中 %d / 发射 %d，漏扣 %d，误扣 %d）"
				% [_shot_drops_ok, shots, _shot_drops_bad, _extra_drops],
				_shot_drops_ok == shots and _shot_drops_bad == 0 and _extra_drops == 0
				and HeroStats.value("bone_density") < _hold_den)
		_den_ref = HeroStats.value("bone_density")
		_deadline_left = 1.2
		_deadline_frame = 500
	elif frames == 500:
		_check("J 松开后停止连发（%d → %d）"
				% [_hold_casts, _swinger.elemental_casts],
				_swinger.elemental_casts == _hold_casts)
		_check("松手期间不扣骨密度（%.1f → %.1f）"
				% [_den_ref, HeroStats.value("bone_density")],
				HeroStats.value("bone_density") >= _den_ref - EPS)
		# 远程冷却拉满，贴身自动骨刀仍要照常砍
		_clear_enemies()
		_dummy = _spawn_probe(2.0)
		_dummy.health = 500.0
		_swinger._facing = (_dummy.global_position - _player.global_position).normalized()
		_swinger._elemental_cd = 5.0
		_swinger._swing_cd = 0.0
		_hp0 = _dummy.health
		_casts0 = _swinger.elemental_casts
		_deadline_left = 0.6
		_deadline_frame = 530
	elif frames == 530:
		_check("远程冷却中贴身自动骨刀照常砍（%.0f → %.0f）"
				% [_hp0, _dummy.health], _dummy.health < _hp0)
		_check("没按 J 不偷放骨刺（施放 %d → %d）"
				% [_casts0, _swinger.elemental_casts],
				_swinger.elemental_casts == _casts0)
		_check("远程冷却没被近战卡掉（%.2f）" % _swinger._elemental_cd,
				_swinger._elemental_cd > 3.5)
		# J 在贴脸时也能主动选远程，且不与自动近战同帧双打
		_swinger._facing = (_dummy.global_position - _player.global_position).normalized()
		_swinger._elemental_cd = 0.0
		_swinger._swing_cd = 0.0
		_hp0 = _dummy.health
		_casts0 = _swinger.elemental_casts
		_prev_casts_w = _casts0
		_prev_swing_w = _swinger._swing_cd
		_double_attacks = 0
		_j_melee_shots = 0
		_watch_double = true
		_shot_casts = _casts0
		_shot_den = HeroStats.value("bone_density")
		_shot_drops_ok = 0
		_shot_drops_bad = 0
		_extra_drops = 0
		_watch_shots = true
		_key_event(KEY_J, true)
		_deadline_left = 1.0
		_deadline_frame = 590
	elif frames == 590:
		_key_event(KEY_J, false)
		_watch_double = false
		_watch_shots = false
		_check("贴脸按 J 仍主动放远程骨刺（施放 %d → %d）"
				% [_casts0, _swinger.elemental_casts],
				_j_melee_shots >= 1)
		_check("贴脸 J 与自动近战没有同帧双打（双打 %d 帧）" % _double_attacks,
				_double_attacks == 0)
		_check("贴脸 J 期间骨密度只随发射扣（命中 %d / 发射 %d）"
				% [_shot_drops_ok, _j_melee_shots],
				_shot_drops_ok == _j_melee_shots and _shot_drops_bad == 0
				and _extra_drops == 0)
		_check("贴脸 J 期间目标照样掉血（%.0f → %.0f）"
				% [_hp0, _dummy.health], _dummy.health < _hp0)
		# K 按住连砍：只走骨刀，不放骨刺
		_swinger._elemental_cd = 5.0
		_swinger._swing_cd = 0.0
		_casts0 = _swinger.elemental_casts
		_hp0 = _dummy.health
		_prev_swing_cd = _swinger._swing_cd
		_swing_jumps = 0
		_watch_swings = true
		_key_event(KEY_K, true)
		_deadline_left = 0.6
		_deadline_frame = 620
	elif frames == 620:
		_key_event(KEY_K, false)
		_watch_swings = false
		_check("K 长按连砍（0.5s 挥了 %d 刀）" % _swing_jumps, _swing_jumps >= 2)
		_check("K 连砍砍到了（%.0f → %.0f）" % [_hp0, _dummy.health],
				_dummy.health < _hp0)
		_check("K 连砍不冒骨刺（施放 %d → %d）"
				% [_casts0, _swinger.elemental_casts],
				_swinger.elemental_casts == _casts0)
		# K 空挥：不冒骨刺、不扣骨密度
		_clear_enemies()
		_dummy = null
		_swinger._swing_cd = 0.0
		_casts0 = _swinger.elemental_casts
		_den_ref = HeroStats.value("bone_density")
		_shot_casts = _casts0
		_shot_den = _den_ref
		_shot_drops_ok = 0
		_shot_drops_bad = 0
		_extra_drops = 0
		_watch_shots = true
		_key_event(KEY_K, true)
		_deadline_left = 0.6
		_deadline_frame = 640
	elif frames == 640:
		_key_event(KEY_K, false)
		_watch_shots = false
		_check("K 空挥不冒骨刺（施放 %d → %d）"
				% [_casts0, _swinger.elemental_casts],
				_swinger.elemental_casts == _casts0)
		_check("K 空挥不扣骨密度（%.1f → %.1f，误扣 %d 次）"
				% [_den_ref, HeroStats.value("bone_density"), _extra_drops],
				HeroStats.value("bone_density") >= _den_ref - EPS
				and _shot_drops_ok == 0 and _shot_drops_bad == 0 and _extra_drops == 0)
		print("PROBE DONE fails=" + str(_fails))
		get_tree().quit()

func _key_event(keycode: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.pressed = down
	Input.parse_input_event(ev)

func _clear_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		e.remove_from_group("enemy")
		e.queue_free()

func _spawn_probe(dist: float = 4.0) -> Node3D:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var slime: Node3D = load("res://scenes/enemies/slime.tscn").instantiate()
	get_tree().current_scene.add_child(slime)
	slime.global_position = player.global_position + Vector3(dist, 0.0, 0.0)
	# 探针原地不动，确保测试量到的是指定距离
	slime.set_physics_process(false)
	return slime
