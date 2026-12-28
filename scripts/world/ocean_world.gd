extends "res://scripts/world/world.gd"
## 海洋关卡的世界部分（2026-12-21，侧视 3D 版）。
##
## 地图是一块横着的海水剖面（见 ocean_level.gd）：世界 Y 就是上/下深度。
## 这里只管环境（深海蓝背景/环境光）和海底的珊瑚剪影；F5/F9 等继承自 world.gd。

const PROP_DIR := "res://assets/sprites/props"
const ARENA_BOTTOM_Y := -18.0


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
		env.ambient_light_energy = 0.65
		env.fog_enabled = false
		world_env.environment = env
	var sun := $Sun as DirectionalLight3D
	if sun != null:
		sun.light_color = theme.get("sun", Color.WHITE)
		sun.light_energy = float(theme.get("sun_energy", 1.1))


## 海底珊瑚剪影：远处一排（z=-5，压暗）+ 近处几株（z=-1.5）。固定种子，每次一样。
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
	for i in 26:
		var x := -84.0 + i * 6.6 + rng.randf_range(-1.8, 1.8)
		_place_coral(holder, tex, Vector3(x, ARENA_BOTTOM_Y - 0.3, -5.0),
				rng.randf_range(1.1, 1.8), Color(0.42, 0.58, 0.84))
	for i in 10:
		var x := -72.0 + i * 16.0 + rng.randf_range(-4.0, 4.0)
		_place_coral(holder, tex, Vector3(x, ARENA_BOTTOM_Y + 0.1, -1.5),
				rng.randf_range(0.7, 1.05), Color(0.78, 0.88, 0.98))


func _place_coral(holder: Node3D, tex: Texture2D, at: Vector3, scale_mul: float, tint: Color) -> void:
	var s := Sprite3D.new()
	s.texture = tex
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.cast_shadow = 0
	s.pixel_size = 0.028 * scale_mul
	s.position = at
	s.modulate = tint
	holder.add_child(s)
