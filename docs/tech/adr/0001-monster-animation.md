# ADR 0001 · 怪物逐帧使用 AnimatedSprite3D

- 状态：已接受
- 日期：2026-11-23
- 相关：docs/怪物美术标准.md、scripts/enemies/enemy_base.gd

## 背景

当前 6 个怪物需要逐帧动画；已有 64/96/128/160 四档最终帧和 6×5/6×4/6×1 动作表。旧实现是单个 Sprite3D 静态贴图。需要在不改数值/碰撞/掉落的前提下接入动画，并让美术可以按标准独立出图。

## 决策

1. 每个怪物一个目录 assets/sprites/monsters/<id>/，每个动作<action>_NN.png。
2. 场景的 Sprite 节点改为 AnimatedSprite3D；EnemyBase 在 _ready 构建 SpriteFrames。
3. 12 FPS；idle/move/hover 循环；attack/hurt/death/spawn 单次。
4. 状态映射：无目标 idle；移动 move；蓄势/攻击 attack；受击 hurt；死亡 death；出生 spawn；巨熊 SLAM/ROAR 用 special_slam/special_roar；？？？用 hover/special。
5. 脚底锚点 offset.y = 帧高 / 2；素材朝右，向左 flip_h。
6. 保留 EnemyBase 的血量、受击闪白、击退、元素染色、掉落；动画只换视觉层。

## 备选方案

- 单个 Sprite3D + AtlasTexture 每帧换 region：可行，但状态/循环/信号要自己实现，AnimatedSprite3D 已提供。
- 骨骼/Shader flipbook：更灵活，但当前是像素逐帧，成本和风格不匹配。
- 每个怪物单独脚本播动画：重复状态机，不如 EnemyBase 统一。

## 后果

- 好处：美术按目录交付即可；动画/朝向/受击/死亡统一；测试可在场景层验证。
- 代价：每个场景要维护 offset；帧缺失会静默缩短动画；需要在测试里守住帧数/尺寸/offset。
- 未解决：攻击命中逻辑仍由 _winding_up 计时，不跟 attack_03 帧事件绑定；这是后续 spec 的候选。
