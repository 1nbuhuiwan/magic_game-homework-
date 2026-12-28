extends "res://scripts/world/world.gd"
## 维度关卡的世界部分。
##
## 森林以外的维度共用**同一套场景骨架**，只在 `_ready` 里照着
## `Dimensions.theme()` 换地面颜色、天空/雾、阳光，再沿竞技场边缘撒一圈摆件。
## 所以加一个维度只要往 dimensions.gd 的表里加一行，不用再手摆一个 .tscn。
##
## 其余（开局清状态、F5/F9/R/TAB）全继承自 world.gd。

const PROP_DIR := "res://assets/sprites/props"
const TERRAIN_DIR := "res://assets/sprites/terrain"
const TERRAIN_IDS := ["desert", "swamp", "volcano", "glacier"]
const TERRAIN_UV_SCALE := Vector3(1.125, 1.125, 1.0)
const TERRAIN_UV_OFFSET := Vector3(-0.0625, -0.0625, 0.0)

@onready var _ground_mesh: MeshInstance3D = $Ground/Mesh


func _ready() -> void:
	super()
	# 维度主角不吃法师那套（温度/湿度/精神）—— 有专属数值的换成他自己的数值，
	# 没有专属数值的基础版（火焰人 / 冰人）也不用森林三条，免得背地里吃惩罚。
	if HeroStats.active() or Dimensions.hero_sprite(Dimensions.current_id) != "":
		Survival.active = false
	_apply_theme()


func _apply_theme() -> void:
	var theme := Dimensions.theme()

	# 地面：白名单维度优先用整张地表贴图（150m 地面居中、不重复、保留原图色）；
	# 贴图还没导入时回退到原来的草地贴图 + 维度染色。
	var mat := _ground_mesh.material_override as StandardMaterial3D
	if mat != null:
		mat = mat.duplicate() as StandardMaterial3D
		var terrain_path := _terrain_path(Dimensions.current_id)
		var terrain_tex: Texture2D = null
		if terrain_path != "" and ResourceLoader.exists(terrain_path):
			terrain_tex = load(terrain_path) as Texture2D
		if terrain_tex != null:
			mat.albedo_texture = terrain_tex
			mat.albedo_color = Color.WHITE
			mat.uv1_scale = TERRAIN_UV_SCALE
			mat.uv1_offset = TERRAIN_UV_OFFSET
			mat.texture_repeat = false
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		else:
			mat.albedo_color = theme.get("ground", Color.WHITE)
		_ground_mesh.material_override = mat

	# 天空 + 雾：雾把远处的地面边吃掉，就不用再摆一圈墙
	var world_env := $WorldEnvironment as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env := world_env.environment.duplicate() as Environment
		env.background_color = theme.get("sky", env.background_color)
		env.ambient_light_color = theme.get("ambient", env.ambient_light_color)
		env.fog_enabled = true
		# 雾色跟**环境光**走而不是天空色：近黑的天空（比如圣殿），
		# 拿它当雾色会把整个场地糊成一团黑，什么都看不见。
		env.fog_light_color = theme.get("ambient", Color(0.3, 0.3, 0.34))
		env.fog_density = 0.010
		world_env.environment = env

	var sun := $Sun as DirectionalLight3D
	if sun != null:
		sun.light_color = theme.get("sun", Color.WHITE)
		sun.light_energy = float(theme.get("sun_energy", 1.1))

	_scatter_props(theme)


func _terrain_path(id: String) -> String:
	if not id in TERRAIN_IDS:
		return ""
	return "%s/%s.png" % [TERRAIN_DIR, id]


## 沿竞技场边缘撒一圈摆件。**随机种子固定**，同一个维度每次进来摆位一样。
func _scatter_props(theme: Dictionary) -> void:
	var prop_name := str(theme.get("prop", ""))
	var count := int(theme.get("props", 0))
	if prop_name == "" or count <= 0:
		return
	var path := "%s/%s.png" % [PROP_DIR, prop_name]
	if not ResourceLoader.exists(path):
		push_warning("维度的边界贴图不存在：%s" % path)
		return
	var tex: Texture2D = load(path)
	var level := get_node_or_null("Level")
	var arena := 39.6
	if level != null and "arena_radius" in level:
		arena = float(level.arena_radius)
	var holder := Node3D.new()
	holder.name = "Props"
	add_child(holder)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Dimensions.current_id)
	for i in count:
		var a := TAU * float(i) / float(count) + rng.randf_range(-0.09, 0.09)
		var r := arena * rng.randf_range(1.05, 1.55)
		var s := Sprite3D.new()
		s.texture = tex
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.pixel_size = 0.055
		# offset 把贴图整体抬起来，底部正好落在地面上；新 64px 素材脚底在 61 行
		s.offset = Vector2(0, tex.get_height() * 0.5 - 2)
		var sc := rng.randf_range(0.9, 1.6)
		s.scale = Vector3(sc, sc, sc)
		s.position = Vector3(cos(a) * r, 0.0, sin(a) * r)
		holder.add_child(s)
