extends "res://scripts/world/world.gd"
## 海洋关卡的世界部分（2026-12-21）。
##
## 和森林/沙漠不同：地图是**横向长条**，三条赛道（海面/浅海/深海）的水面由
## `ocean_level.gd` 现铺；这里只管环境（深海蓝天空/环境光/太阳）和珊瑚摆件。
## 其余（开局清状态、F5/F9）继承自 world.gd。

const PROP_DIR := "res://assets/sprites/props"


func _ready() -> void:
	super()
	# 维度主角不吃法师那套（温度/湿度/精神）—— 左下角换成鲨鱼娘自己的三条数值
	if HeroStats.active():
		Survival.active = false
	_apply_theme()
	_scatter_corals()


func _apply_theme() -> void:
	var theme := Dimensions.theme()
	var world_env := $WorldEnvironment as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env := world_env.environment.duplicate() as Environment
		env.background_color = theme.get("sky", env.background_color)
		env.ambient_light_color = theme.get("ambient", env.ambient_light_color)
		env.fog_enabled = true
		env.fog_light_color = theme.get("ambient", Color(0.3, 0.3, 0.34))
		env.fog_density = 0.008
		world_env.environment = env
	var sun := $Sun as DirectionalLight3D
	if sun != null:
		sun.light_color = theme.get("sun", Color.WHITE)
		sun.light_energy = float(theme.get("sun_energy", 1.1))
	# 底下的水面（竞技场之外）压成深海蓝；三条赛道的亮色由关卡脚本铺在上面
	var mesh := $Ground/Mesh as MeshInstance3D
	if mesh != null:
		var mat := mesh.material_override as StandardMaterial3D
		if mat != null:
			mat = mat.duplicate() as StandardMaterial3D
			mat.albedo_color = Color(0.30, 0.45, 0.62)
			mesh.material_override = mat


## 珊瑚摆件：沿竞技场上下沿各摆一排（固定种子，每次进来一样）。
func _scatter_corals() -> void:
	var path := "%s/coral.png" % PROP_DIR
	if not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261221
	var holder := Node3D.new()
	holder.name = "Corals"
	add_child(holder)
	for i in 28:
		var x := -86.0 + i * 6.4 + rng.randf_range(-1.6, 1.6)
		for zbase in [-20.6, 20.6]:
			var s := Sprite3D.new()
			s.texture = tex
			s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			s.cast_shadow = 0
			s.pixel_size = 0.03 * rng.randf_range(0.7, 1.15)
			s.position = Vector3(x + rng.randf_range(-2.0, 2.0), 0.0, zbase + rng.randf_range(-0.8, 0.8))
			holder.add_child(s)
