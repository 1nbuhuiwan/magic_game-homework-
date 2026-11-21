extends Node
## 全局事件总线。
##
## 跨系统的通信统一走这里：系统 A 只管 emit，不需要知道系统 B 存不存在。
## 这样 HUD、音效、任务、存档都能独立增删，不会互相牵扯成一团。
## 用法：EventBus.enemy_died.connect(_on_enemy_died)

signal player_spawned(player: Node3D)

## 玩家倒下（血条归零）。死亡结算界面听这个。
signal player_died()

## 到达存档点（小镇）。HUD 用它弹一句提示。
signal checkpoint_saved()

signal player_health_changed(current: float, maximum: float)
signal player_mana_changed(current: float, maximum: float)
signal player_xp_changed(current: float, maximum: float)
signal player_leveled_up(level: int)
signal player_damaged(amount: float)

signal enemy_died(enemy: Node3D, at: Vector3)
signal damage_dealt(target: Node, amount: float, at: Vector3)

signal dialogue_requested(dialogue_id: String)
signal dialogue_started()
signal dialogue_finished()

signal interact_target_changed(target: Node3D)
signal camera_shake_requested(strength: float, duration: float)

## 森林：获得一个元素微精灵的加护（HUD 弹提示）。
signal micro_spirit_acquired(name: String)
## 到达圣殿入口；维度能力/难度后续接入。
signal temple_reached()

## 森林护法者祭坛 / 隐藏宝箱。
signal guardian_reached(name: String)
signal hidden_cache_found(name: String)
