# RePPIT 方案报告

> **历史文档（2026-11-21 前后的记录，仅作过程留档）**：术语与现状以 [GLOSSARY.md](../../../GLOSSARY.md) 和 [README](../../README.md) 为准；文中出现的旧称（主法师 / 祝福法师 / 新森林 / 自检 / 沼泽 / 神殿 等）对照 GLOSSARY 的「术语迁移」。

## 森林关 Sylwen 角色表现与魔法书成长闭环

> 对应调研：research.md
> 核心功能：玩家在森林中移动、自动/主动施法、击杀成长，魔法书改变 build，死亡后可重开。
> 目标：在一个可玩的森林关里，把“场景可读、角色统一、成长可视化、边界不卡死”四件事同时做成立。

## 1. 方案定位

本方案不追求把七个维度全部做完，而是选森林关做一个纵向切片：

- 一张 200 × 96 的可探索森林地图；
- 一个 21 帧的 Sylwen 主角；
- 一套 6 格装备、3 星、3 法杖槽的魔法书；
- 一套从击杀到属性、从属性到战斗的成长反馈；
- 一套能覆盖死亡、暂停和重开的边界流程。

这样可以用较小成本验证“2.5D 场景 + 2D 角色 + 数据驱动成长”是否是正确方向，再复用到其他维度。

## 2. 玩家循环

一局森林的循环设计为：

1. 进入森林，出现在出生点，HUD 显示生命、法力、温度、湿度、精神；
2. 玩家用 WASD 走位，自动施法攻击附近敌人；
3. K 放普通卷轴，J 放元素攻击，长按自动连发；
4. 击杀敌人获得经验，升级后获得成长；
5. 打开魔法书/背包，调整 6 个装备位、3 星和法杖上的祝福卷轴；
6. TAB 在主法师和已获得加护之间切换；
7. 血量归零后进入死亡结算，选择回小镇或重开本关。

方案的关键不是每一步都做满，而是让玩家在 10 到 20 分钟内能感知“我变强了”和“我为什么死”。

## 3. 总体架构

森林关的场景树可以概括为：

    forest_level.tscn
    ├─ WorldEnvironment / Sun / CameraRig
    ├─ Ground（200 × 96 网格 + forest_ground.gdshader）
    ├─ Water（河道几何）
    ├─ Bridges（两座桥）
    ├─ Trees（视觉树木，不参与碰撞）
    ├─ Boundary / WalkableWalls
    ├─ Player（CharacterBody3D）
    │   ├─ Rig（FrameActor，21 帧 Sylwen）
    │   ├─ SpellCaster（自动施法）
    │   └─ InteractArea
    ├─ Enemies（刷怪容器，上限 28）
    ├─ HUD（CanvasLayer）
    ├─ DeathScreen（CanvasLayer，layer 20）
    └─ PauseMenu（CanvasLayer，layer 15）

数据层：

    MageData（resources/mages/*.tres）
    SpellData（resources/spells/*.tres）
    SpellBook（单例：6 格、3 星、法杖槽、bonus）
    GameState（生命、法力、死亡、击杀）
    Survival（温度/湿度/精神）
    SaveSystem（存档点、等级、装备）

调用关系：

    Player._physics_process
      → FrameActor.set_motion
      → SpellCaster 自动施法
      → Mage.active_spell / SpellBook.bonus
      → GameState / Survival / HUD

## 4. 森林地图方案

### 4.1 地面

- 用一块 200 × 96 的网格承载整张地图，uv 对应地图贴图；
- forest_ground.gdshader 把 map_mask 当遮罩，在草地纹理和土路纹理之间平滑混合；
- 这样避免逐格 TileMap 的接缝和大量节点，也避免把地图直接贴成一个平面。
- 地面只负责视觉，碰撞由单独的 StaticBody3D 承担。

### 4.2 水域与桥

- 河道用一块 BoxMesh 表示，位置和宽度由常量 RIVER_CENTER_X、RIVER_WIDTH、RIVER_Z0、RIVER_Z1 决定；
- 两座桥在 z = 12.27 和 z = 22.37，桥面宽度大于河道，保证玩家可以通过；
- 水域和边界使用碰撞体阻挡，草地和道路可走；
- 树木只做视觉，不参与碰撞，避免玩家被树干卡住。

### 4.3 刷怪与空间

- 敌人容器上限 28；
- 初始生成后每 3 秒补 2 只，到达上限后延迟 2 秒再尝试；
- 玩家出生点、神殿、微精灵殿堂、守护者神龛、隐藏宝箱都使用固定坐标，保证每局起点一致。

## 5. Sylwen 角色方案

### 5.1 动作表

最终角色采用 6 × 4 动作表，21 帧：

| 行 | 动作 | 帧数 | 播放 |
| --- | --- | --- | --- |
| 1 | idle | 4 | 循环 |
| 2 | walk | 6 | 循环 |
| 3 | attack | 5 | 单次，结束回 idle |
| 4 | death | 6 | 单次，停末帧 |

最终单帧 128 × 128 RGBA，脚底 y = 127，中轴 x = 64，15 FPS。角色在世界中的高度为 1.56 米，pixel_size 按第一帧纹理高度动态计算，避免换素材后脚底漂移。

### 5.2 FrameActor

FrameActor 是角色表现的唯一入口：

- set_palette(id)：按 assets/sprites/actors/id/ 载入 idle/walk/attack/death，缺动作时回退 idle；
- set_motion(amount, face_left)：根据移动量切 walk/idle，并处理翻转；
- play_attack()：播放一次 attack，0.333 秒后回到当前移动状态；
- play_death()：播放一次 death，停在末帧；
- set_tint()：受击、失温、精神崩溃等状态染色；
- Sprite3D 使用 billboard、alpha cut、Nearest，保证 2.5D 可读和像素清晰。

### 5.3 朝向

当前试装素材本身朝右，因此：

- _art_faces_left = false；
- 向左移动时 flip_h = true，显示朝左；
- 向右移动时 flip_h = false，显示朝右；
- 未来若换成素材朝左的版本，只需把 _art_faces_left 改为 true，不改玩家逻辑。

朝向是这次实际踩过的坑：素材方向和代码假设必须在一处声明，并用测试锁住，不能靠“看起来差不多”。

### 5.4 四个微精灵

- 火/冰/风/秘法四个 96 × 96 图标；
- 非人形，不使用尖帽、长袍、胡子；
- 用于开局选择、殿堂和 HUD；
- 不参与玩家操作，避免把“元素”误做成四个可玩角色。

## 6. 魔法书方案

### 6.1 数据模型

- 6 个装备位，空位用空字符串；
- 每件最高 3 星，每星 +45% 威力、副作用 -28%；
- 法杖 3 个祝福卷轴槽，插着不消耗；
- 书与卷轴分离：书可反复放、有冷却；卷轴一次性，祝福卷轴可插法杖；
- 被动效果通过 bonus(kind) 汇总，目前覆盖速度、生命、法力、经验、精神、温度、湿度。

### 6.2 战斗接入

- SpellCaster 读取 Mage.active_spell() 和 SpellBook.bonus()；
- K 普攻不推温度，J 元素攻击推温度，长按自动连发；
- E 放魔法书，Q 放维度专属技能，TAB 切换已获得加护；
- HUD 显示三条生存数值、技能格、魔法书状态和输出反馈。

### 6.3 存档

- 存档记录等级、经验、生命、法力、击杀、剧情旗标；
- 魔法书记录 blessed、equipped、stars、weapon_scrolls、scroll_bonus；
- 死亡回存档点时回滚到上次小镇状态，避免“死了还保留本关升级”的漏洞。

## 7. 表现与交互

- 45° 固定俯视，相机跟随玩家，滚轮缩放；
- 角色和树都正对相机，地面保留透视；
- HUD 固定在屏幕左下/底部，死亡面板在 layer 20，高于 HUD 和暂停菜单；
- 受击、失温、精神崩溃通过 tint 和数值条反馈；
- 交互键 F 统一处理 NPC、石碑、门。

## 8. 死亡与边界

死亡流程：

1. GameState.health 归零；
2. GameState.dead = true，发出 player_died；
3. DeathScreen 刷新战绩，显示面板；
4. get_tree().paused = true，冻住整局；
5. 玩家选择回小镇或重开本关；
6. 换场景前先 get_tree().paused = false。

这里有一个必须写进方案的约束：死亡结算不能假设所有关卡都有生存关字段。森林关没有 SURVIVE_TIME，刷新战绩必须用 get() 探测，否则运行时报错，表现为“死了以后卡死”。

## 9. 美术管线

1. 用 AI 生成 6 × 4 动作表，要求透明底、无阴影、同一角色、同一比例；
2. 按 alpha 连通域切出 21 帧，按 4/6/5/6 分组；
3. 每帧按角色包围盒裁切、等比缩放到 128，脚底贴底，中轴居中；
4. 四个微精灵按 2 × 2 切出，缩放到 96；
5. 生成 768 × 512 参考表，更新 docs/美术标准.md 和 docs/AI生图美术规范.md；
6. 游戏内验证朝向、脚底、比例、HUD 图标和死亡面板。

美术标准的核心约束：

- 单帧 128 × 128 RGBA；
- 脚底 y = 127，中轴 x = 64；
- 15 FPS；
- 法杖必须完整在格内；
- 不允许尖帽、长袍、法术书、巨大水晶球法杖；
- 不允许烘焙阴影/白底/网格线/文字。

## 10. 关键接口

| 接口 | 输入 | 输出/副作用 |
| --- | --- | --- |
| FrameActor.set_palette(id) | 角色 id | 载入 4 套动作，设置脚底偏移 |
| FrameActor.set_motion(amount, face_left) | 移动量、朝向 | 切 idle/walk、翻转 |
| FrameActor.play_attack() | 无 | 播放 attack |
| FrameActor.play_death() | 无 | 播放 death 并停末帧 |
| Mage.cycle_active() | 无 | 切换主法师/加护 |
| SpellBook.bonus(kind) | 属性名 | 汇总书/卷轴/法杖加成 |
| GameState.damage_player(amount) | 伤害 | 扣血、发信号、触发死亡 |
| DeathScreen._refresh_stats() | 无 | 安全读取关卡字段、刷新面板 |

## 11. 方案对比

| 方案 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- |
| 3D 角色骨骼 | 动作自由 | 成本高，和现有 2D 美术不统一 | 不采用 |
| 纯 2D TileMap | 实现简单 | 失去 2.5D 纵深，树/水/桥表现弱 | 不采用 |
| 地图直接贴图 | 最快 | 像一张贴纸，缺少地面层次 | 不采用 |
| 遮罩 + 着色器 + 碰撞 | 画面连续、性能稳、可替换 | 需要维护地图遮罩 | 采用 |
| 硬编码魔法书效果 | 改起来快 | 数据膨胀、HUD/战斗容易不一致 | 不采用 |
| 字典/资源数据驱动 | 可扩展、可存档、可测试 | 初期要设计字段 | 采用 |

## 12. 风险与对策

| 风险 | 影响 | 对策 |
| --- | --- | --- |
| AI 动作不一致 | 21 帧风格漂移 | 固定参考图、固定 6 × 4 布局、逐帧验收 |
| 素材方向错误 | 左走右脸 | _art_faces_left + 自动测试 |
| 透明底不稳 | 白边/阴影 | 透明 PNG、alpha 连通域、逐帧去白 |
| walk 帧不完整 | 滑步/单腿 | 6 帧 walk 标准 + 参考包动作对照 |
| 死亡暂停卡死 | 无法重开 | 死亡结算安全读字段 + 回归测试 |
| 刷怪过多 | 帧率下降 | 上限 28、分批生成、对象池/清理 |
| 魔法书数据不一致 | HUD 与实际效果不符 | bonus() 单一入口，存档覆盖 |

## 13. 验收标准

- 森林地图 200 × 96，草地/道路可走，水域阻挡，两座桥可过；
- Sylwen 21 帧，idle 4 / walk 6 / attack 5 / death 6，128 × 128，15 FPS；
- 左移朝左、右移朝右，自动测试通过；
- K/J 与长按施法正常，TAB 能切换加护；
- 魔法书 6 格、3 星、3 法杖槽，bonus 生效；
- 死亡面板可见、暂停正确、能重开/回城；
- 全量 230 PASS，森林冒烟 16 PASS；
- 关键资源可整体替换，不修改场景脚本。

## 14. 交付物

- 代码：scripts/world/forest_level.gd、scripts/player/frame_actor.gd、scripts/player/player.gd、scripts/core/spell_book.gd、scripts/ui/death_screen.gd；
- 资源：assets/sprites/actors/sylwen_player/、assets/sprites/ui/portrait_*.png；
- 美术规范：docs/美术标准.md、docs/AI生图美术规范.md、docs/sylwen_pose_sheet_reference.png；
- 测试：tests/suites/forest_level_test.tscn 及现有 10 个测试套件；
- 文档：本目录下 research.md、proposal.md、plan.md、test.md。
