extends Node3D
## 沙漠展示截图工具（可重复执行）：
##   user://desert_lineup.png  五台机器人全家福（隐藏 HUD，尽量占画面）
##   user://desert_melee.png   真实骨刀命中粒子峰值近景（玩家 + 怪物 + 火星 + 斩痕）
##   user://desert_ranged.png  真实远程弹体命中粒子峰值近景（玩家 + 怪物 + 碎粒）
##
## 全部走真实沙漠关卡、真实主角与怪物场景、真实命中路径（SpellCaster._melee_swing /
## _spawn_projectile → EnemyBase.take_hit），不贴假图。截图统一走 tests/support/screenshot.gd。
## 命中后约 0.08 秒截图；没有实际掉血会直接失败退出。
## 输出写到 user://，不会改仓库文件。镜头参数可在检查器里调（本场景根节点导出变量）。

const Shot := preload("res://tests/support/screenshot.gd")
const BURST := preload("res://scripts/fx/hit_burst.gd")
const LEVEL_SCENE := "res://scenes/world/desert_level.tscn"
const ROBOT_SHIELD := "res://scenes/enemies/robot_shield.tscn"
const ROBOT_CANNON := "res://scenes/enemies/robot_cannon.tscn"
const ROBOT_BLADE := "res://scenes/enemies/robot_blade.tscn"
const ROBOT_BOMB := "res://scenes/enemies/robot_bomb.tscn"
const BOSS_ROBOT := "res://scenes/enemies/boss_robot.tscn"

@export_group("全家福镜头")
@export var lineup_focus := Vector3(0.0, 2.1, -0.3)
@export var lineup_pitch := -20.0
@export var lineup_yaw := 0.0
@export var lineup_distance := 11.8
@export var lineup_fov := 38.0

@export_group("命中近景镜头")
@export var closeup_pitch := -22.0
@export var closeup_yaw := 0.0
@export var closeup_fov := 38.0
@export var melee_focus := Vector3(0.85, 1.25, 0.0)
@export var melee_distance := 4.8
@export var ranged_focus := Vector3(2.0, 1.2, 0.0)
@export var ranged_distance := 6.2

@export_group("演出摆位")
@export var melee_enemy_pos := Vector3(1.55, 0.0, 0.0)
@export var ranged_enemy_pos := Vector3(4.2, 0.0, 0.0)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	Dimensions.select("desert")
	Mage.set_hero(Dimensions.hero_mage("desert"))
	HeroStats.setup("skeleton")
	GameState.reset_all()
	TempleProgress.cleared.clear()

	var holder := Node.new()
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	var err := get_tree().change_scene_to_file(LEVEL_SCENE)
	if err != OK:
		push_error("[沙漠展示] 无法打开沙漠关卡：%s" % str(err))
		get_tree().quit(1)
		return
	for i in 120:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		if cs != null and cs.has_node("Player") and cs.has_node("CameraRig") \
				and cs.has_node("Level"):
			break
	var level := get_tree().current_scene
	if level == null or not level.has_node("Player"):
		push_error("[沙漠展示] 沙漠关卡没有加载出来")
		get_tree().quit(1)
		return
	await _wait_frames(2)

	_hide_ui(level)
	var level_node := level.get_node_or_null("Level")
	var enemies_root := level_node.get_node_or_null("Enemies") if level_node != null else null
	if level_node != null:
		level_node.set_process(false)
		level_node.set_physics_process(false)
	if enemies_root != null:
		for child in enemies_root.get_children():
			child.queue_free()
	var proj_root := level.get_node_or_null("Projectiles")
	if proj_root != null:
		for child in proj_root.get_children():
			child.queue_free()
	var player := level.get_node_or_null("Player") as Node3D
	var caster: Node = player.get_node_or_null("SpellCaster") if player != null else null
	if player != null:
		player.set_physics_process(false)
		player.global_position = Vector3.ZERO
		var plate := player.get_node_or_null("Nameplate") as Node3D
		if plate != null:
			plate.visible = false
	if caster != null:
		caster.set_process(false)

	if enemies_root == null:
		push_error("[沙漠展示] 找不到 Level/Enemies")
		get_tree().quit(1)
		return

	# ── 1. 五台机器人全家福 ───────────────────────────────────────────
	if player != null:
		player.visible = false
	var lineup_specs := [
		{"scene": ROBOT_SHIELD, "pos": Vector3(-5.0, 0.0, 0.3), "flip": false},
		{"scene": ROBOT_CANNON, "pos": Vector3(-2.8, 0.0, 1.0), "flip": false},
		{"scene": ROBOT_BLADE, "pos": Vector3(2.8, 0.0, 1.0), "flip": true},
		{"scene": ROBOT_BOMB, "pos": Vector3(5.0, 0.0, 0.3), "flip": true},
		{"scene": BOSS_ROBOT, "pos": Vector3(0.0, 0.0, -1.5), "flip": false},
	]
	var lineup: Array[Node3D] = []
	for spec in lineup_specs:
		var enemy := _spawn_enemy(enemies_root, str(spec["scene"]), spec["pos"],
				bool(spec["flip"]))
		if enemy != null:
			lineup.append(enemy)
	await _wait_seconds(0.6)
	_apply_camera(level, lineup_focus, lineup_pitch, lineup_yaw,
			lineup_distance, lineup_fov)
	await _wait_frames(3)
	await _wait_render()
	_report_shot(self, "user://desert_lineup.png", "五台机器人全家福")
	for enemy in lineup:
		if is_instance_valid(enemy):
			enemy.queue_free()
	await _wait_frames(3)

	# ── 2. 真实骨刀命中粒子峰值 ───────────────────────────────────────
	if player != null:
		player.visible = true
		player.global_position = Vector3.ZERO
	var melee_enemy := _spawn_enemy(enemies_root, ROBOT_SHIELD, melee_enemy_pos, true)
	if melee_enemy != null:
		melee_enemy.health = maxf(melee_enemy.health, 9999.0)
	if caster != null:
		caster.set("_facing", Vector3.RIGHT)
		caster.set("_swing_cd", 0.0)
	await _wait_seconds(0.6)
	_apply_camera(level, melee_focus, closeup_pitch, closeup_yaw,
			melee_distance, closeup_fov)
	await _wait_frames(3)
	var melee_hp_before: float = melee_enemy.health if melee_enemy != null else 0.0
	if caster != null:
		caster.call("_melee_swing")
	var melee_hit: bool = melee_enemy != null and is_instance_valid(melee_enemy) \
			and melee_enemy.health < melee_hp_before
	if not melee_hit:
		push_error("[沙漠展示] 骨刀近战没有实际命中，截图失败")
		get_tree().quit(1)
		return
	await _wait_after_hit()
	await _wait_render()
	var melee_particles := get_tree().get_nodes_in_group(BURST.GROUP).size()
	if melee_particles <= 0:
		push_error("[沙漠展示] 骨刀命中后没有受击粒子，截图失败")
		get_tree().quit(1)
		return
	_report_shot(self, "user://desert_melee.png",
			"骨刀命中峰值（粒子节点 %d）" % melee_particles)
	if melee_enemy != null and is_instance_valid(melee_enemy):
		melee_enemy.queue_free()
	for node in get_tree().get_nodes_in_group(BURST.GROUP):
		node.queue_free()
	await _wait_frames(3)

	# ── 3. 真实远程弹体命中粒子峰值 ───────────────────────────────────
	var ranged_enemy := _spawn_enemy(enemies_root, ROBOT_CANNON, ranged_enemy_pos, true)
	if ranged_enemy != null:
		ranged_enemy.health = maxf(ranged_enemy.health, 9999.0)
	await _wait_seconds(0.6)
	_apply_camera(level, ranged_focus, closeup_pitch, closeup_yaw,
			ranged_distance, closeup_fov)
	await _wait_frames(3)
	var ranged_hp_before: float = ranged_enemy.health if ranged_enemy != null else 0.0
	if caster != null and player != null and ranged_enemy != null:
		var spell: Variant = caster.call("current_spell")
		if spell != null:
			var origin := player.global_position \
					+ Vector3.UP * float(caster.get("muzzle_height"))
			var dir := ranged_enemy.global_position - player.global_position
			dir.y = 0.0
			dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.RIGHT
			caster.call("_spawn_projectile", origin, dir, spell, 1.0)
	var hit_seen := false
	for i in 240:
		await get_tree().physics_frame
		if ranged_enemy != null and is_instance_valid(ranged_enemy) \
				and ranged_enemy.health < ranged_hp_before:
			hit_seen = true
			break
	if not hit_seen:
		push_error("[沙漠展示] 远程弹体没有实际命中，截图失败")
		get_tree().quit(1)
		return
	# 命中后约 0.08 秒再截：粒子仍在峰值附近，斩痕/碎粒都看得清。
	await _wait_after_hit()
	await _wait_render()
	var ranged_particles := get_tree().get_nodes_in_group(BURST.GROUP).size()
	if ranged_particles <= 0:
		push_error("[沙漠展示] 远程命中后没有受击粒子，截图失败")
		get_tree().quit(1)
		return
	_report_shot(self, "user://desert_ranged.png",
			"远程命中峰值（粒子节点 %d）" % ranged_particles)
	await _wait_frames(2)
	get_tree().quit()


func _hide_ui(level: Node) -> void:
	for path in ["HUD", "DialogueBox", "BookUI", "DeathScreen", "PauseMenu"]:
		var node := level.get_node_or_null(path)
		if node == null:
			continue
		if node is CanvasLayer:
			(node as CanvasLayer).visible = false
		elif node is CanvasItem:
			(node as CanvasItem).visible = false
		elif "visible" in node:
			node.set("visible", false)
		node.set_process(false)


func _spawn_enemy(parent: Node, path: String, pos: Vector3, flip: bool) -> Node3D:
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var node := scene.instantiate() as Node3D
	if node == null:
		return null
	parent.add_child(node)
	node.global_position = pos
	node.set_physics_process(false)
	if flip:
		var sprite := node.get_node_or_null("Sprite") as SpriteBase3D
		if sprite != null:
			sprite.flip_h = true
	return node


func _apply_camera(level: Node, focus: Vector3, pitch: float, yaw: float,
		distance: float, fov: float) -> void:
	var rig := level.get_node_or_null("CameraRig") as Node3D
	if rig == null:
		return
	rig.set_physics_process(false)
	rig.global_position = focus
	rig.rotation_degrees = Vector3(pitch, yaw, 0.0)
	if "pitch" in rig:
		rig.set("pitch", pitch)
	if "yaw" in rig:
		rig.set("yaw", yaw)
	if "distance" in rig:
		rig.set("distance", distance)
	if "camera_fov" in rig:
		rig.set("camera_fov", fov)
	var cam := rig.get_node_or_null("Camera3D") as Camera3D
	if cam != null:
		cam.position = Vector3(0.0, 0.0, distance)
		cam.fov = fov
		cam.current = true


func _report_shot(from: Node, path: String, note: String) -> void:
	var ok: bool = Shot.shot(from, path)
	if ok:
		print("[截图] %s（%s）→ %s"
				% [path, note, ProjectSettings.globalize_path(path)])
	else:
		print("[截图] %s（%s）未输出（无渲染模式）" % [path, note])


func _wait_frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _wait_render() -> void:
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw


func _wait_seconds(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _wait_after_hit() -> void:
	await _wait_seconds(0.08)
