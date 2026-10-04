class_name SpellData
extends Resource
## 法术数据。
##
## 所有数值都放在资源文件里（resources/spells/*.tres），
## 调平衡时只改资源、不碰代码。想加新法术就复制一份 .tres 再改数值。

@export var display_name: String = "未命名法术"
@export_multiline var description: String = ""

@export_group("属性")
@export var element: Elements.Kind = Elements.Kind.ARCANE

## 每次施法给**施法者自己**推动的数值：{数值id: 量}，正数往上推、负数往下推。
## 这就是"输出是有代价的"那条设计：连续放火球，迟早会过热。
##
## 注意：自己的法术不吃自己的属性抗性。否则火法师永远不会过热，这条设计就废了。
@export var self_push: Dictionary = {}

@export_group("消耗")
@export var mana_cost: float = 4.0
@export var cooldown: float = 0.8

@export_group("伤害")
@export var damage: float = 12.0

@export_group("弹体")
@export var projectile_scene: PackedScene
@export var projectile_speed: float = 18.0
@export var projectile_lifetime: float = 1.8
@export var projectile_count: int = 1
@export var spread_degrees: float = 10.0
