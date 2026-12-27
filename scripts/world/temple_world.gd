extends "res://scripts/world/world.gd"
## 圣殿的世界部分（2026-12-22）：新 3D 地图「六日大教堂 · 太阳中殿」（SolarNave.glb）。
##
## 地图是真正的 3D 模型：36×36 的蓝色大理石太阳罗盘地面、14 根科林斯立柱、
## 玫瑰窗后墙、祭坛台阶、斜射的日光柱 —— 材质都是自发光贴图（见模型 GLB）。
## 这里只配环境（深蓝底、偏亮的冷色环境光、Filmic 色调映射）和太阳；
## 碰撞（地面 + 隐形四壁）在 temple.tscn 里，森林的草地贴图 / 树石摆件不再使用。

const NAVE_SCENE := "res://assets/models/temple/SolarNave.glb"


func _ready() -> void:
	super()
	# 维度主角进圣殿（骷髅人 / 鲨鱼娘 / 火焰人 / 冰人 …）：不吃法师的温度/湿度/精神三条。
	if HeroStats.active() or HeroStats.hero_id in ["flame", "frost"]:
		Survival.active = false
	_apply_environment()


func _apply_environment() -> void:
	var world_env := $WorldEnvironment as WorldEnvironment
	if world_env != null and world_env.environment != null:
		var env := world_env.environment.duplicate() as Environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.05, 0.06, 0.12)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.62, 0.66, 0.82)
		env.ambient_light_energy = 0.75
		env.fog_enabled = false
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		world_env.environment = env
	var sun := $Sun as DirectionalLight3D
	if sun != null:
		sun.light_energy = 1.0
