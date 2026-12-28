# 交接文档 · 2026-10-09

> 新接手项目的人请先读 [docs/process/交接文档.md](docs/process/交接文档.md)；本篇是逐日工作流水账。

> **历史文档（2026-11-21 前后的记录，仅作过程留档）**：术语与现状以 [GLOSSARY.md](GLOSSARY.md) 和 [README](README.md) 为准；文中出现的旧称（主法师 / 祝福法师 / 新森林 / 自检 / 沼泽 / 神殿 等）对照 GLOSSARY 的「术语迁移」。

上一个对话（"讨论2.5D魔法割草游戏设计"）因为历史里塞了 170 张全尺寸截图、
请求体涨到 107MB，被 deepseek 接口以 `413 Payload Too Large` 拒收，救不回来了。
这份文档是它的接续说明。**新对话先读这份，不要试图去翻旧对话。**

## 这是个什么项目

`Mage Odyssey` —— 2.5D 俯视角魔法师割草游戏（类吸血鬼幸存者），Godot 4.7，PC。
画面固定为「3D 场景 + 2D 广告牌精灵 + 45° 俯视相机」。
差异化玩法是三条生存数值（温度/湿度/精神）压进快节奏战斗。
细节看 `README.md`、`docs/游戏说明.md`。

## 当前在做的功能：法器（法杖）+ 皮箱背包 + 祝福卷轴

上一轮用户的四个要求，**前三个已做完、第四个没做**：

1. ✅ 祝福卷轴插在法器上就一直插着，用法器放它**不消耗**（拔下来才回背包）。
2. ✅ 做了法杖：`STAFF` 常量 + `assets/sprites/ui/staff.png`（3 个卷轴槽 `WEAPON_SLOTS`）。
3. ✅ 做了皮箱背包 UI（`scripts/ui/book_ui.gd` 重写，`assets/sprites/ui/case_frame.png`）。
4. ✅ 让用户自己挑"现在卷轴里哪些是祝福卷轴" —— 落在**落叶镇的魔法铺**里。
   `spell_book.gd` 拆成 `SCROLL_IDS`（14 张卷轴的固定名单）+ 可变的 `blessed`；
   玩家在魔法铺里点击切换，走 `SpellBook.set_blessed()` 回写并存档。
   默认仍是那 6 张被动（greed / calm / insulation / dry_ward / vitality / focus）。

## 进度

法器这条线现在是：

- **魔法铺**（落叶镇里店主 NPC，走近按 F）：把卷轴祝成祝福卷轴。
  截图 `docs/magic_shop.png`，界面脚本 `scripts/ui/magic_shop.gd`。
- **武器附魔**：背包里**点法杖**打开的二级菜单，把祝福卷轴附到杖上 / 拔下来。
  截图 `docs/weapon_enchant.png`（在 `scripts/ui/book_ui.gd` 里）。
- 附在杖上的祝福卷轴：被动型插着就一直生效；主动型跟着**普通攻击**一起放（不消耗），
  由 `player_spell_caster.gd` 每次出手时喊 `SpellBook.cast_weapon_scrolls()`。
- **普通卷轴（一次性）**：在背包里的卷轴格里点一下 = **装进「出战栏」**（不会当场用掉！），
  轮到那一格时按 **K** 手动放掉，放完这张就没了、格子自己腾空。
  - 输入动作 `scroll_cast`（K，见 `project.godot`），在 `skills.gd` 的 `_process` 里转发给
    `SpellBook.release_active_scroll()`。
  - 出战栏（那 6 格）现在书和普通卷轴混着放：书按 **E**、卷轴按 **K**，HUD 的技能格会跟着显示 E/K。
  - 祝福卷轴**装不进**出战栏（它绑在法器上）；`equip_scroll()` 会挡住。
  - 装备栏里的卷轴不算被动加成（`bonus()` 里跳过了卷轴），免得"备着待放"的道具白送属性。

自检脚本：`tests/suites/shop_enchant_test.tscn`（魔法铺 + 武器附魔 + 装卷轴/按 K）、
`tools/_boss.tscn`（关卡 BOSS 血条 + 普攻带动法器卷轴 + 按 K 放卷轴）。

## 普攻弹幕：扇形 → 圆

升级不再一上来就把弹幕铺成一整圈，而是**从一束扇形慢慢张开**：
3 发 65°、7 发 163°、11 发 262°，**到 15 发正好接成一整圈 360°**；
之后继续加发数只是"圈更密"，封顶从 15 发提到 **21 发**（20 级到顶）。

- 曲线全在 `scripts/core/progression.gd`：`ring_spread_radians()` 管总张角、
  `pellet_step_radians()` 管相邻间隔。发数永远是奇数，所以**最中间那一发
  永远正对瞄准方向**（施法那边按 `i - (count-1)/2` 居中铺）。
- 接成圈之后间隔改按发数等分 —— 再按 (发数-1) 分的话首尾两发会在正后方叠住。
- 自检：`tests/suites/progression_test.tscn` 打印整条曲线并断言不倒退、15 发成圈、封顶 21 发。
  `tools/_shotgun.tscn` 强制在 2/6/14/22 级各放一次弹幕拍图（写到 user://）。

## 维度（新的开局界面）

开局界面从「选法师」换成了「**选维度**」：`scenes/ui/dimension_menu.tscn`
（`project.godot` 的 `run/main_scene` 已指过去）。只做了最朴素的一版 ——
文字 + 按钮，没有立绘和背景。

- 维度表在 `scripts/core/dimensions.gd`（autoload `Dimensions`），加一行就多一个按钮。
  现在 9 个：森林·精灵 / 沙漠·骷髅人 / 海洋·食人鱼 / 污地·泥人 / 火山·火焰人 /
  冰川·冰人 / 天空·鸟人 / 地下城·鼠人 / 圣殿·最终 BOSS。
- 分流：`flow = "pick"`（森林）→ 走原来的两步选人（`main_menu` → `blessing_menu`）；
  其余 `flow = "straight"` → **不进选人，直接开一局**。
- **圣殿锁着**（`locked`）：它是最终 BOSS 的地方，暂不作起点。
- 「继续游戏」搬到了维度界面；`pause_menu` / `death_screen` 的「回主菜单」也改指维度界面。
- 维度会存档（`save_system.gd` 的 `dimension` 字段）。

「污地·泥人」这个名字是按语意猜的，改 `dimensions.gd` 一行即可。
自检：`tests/suites/dimension_flow_test.tscn`（9 个维度、圣殿锁着、森林/沙漠分流通路）。

## 维度场景 + 人物（基本版）

上一条的"占位"补掉了：**七个可玩维度各自有了场景和主角**。

- **主角**：`tools/gen_dimension_heroes.py` 出 `assets/sprites/parts/<id>/`
  五张分件（head / torso / arm / leg_l / leg_r），锚点和 `docs/美术标准.md`
  里法师那套完全一致，所以 rig 的常量一个字没动。
  数值写在 `dimensions.gd` 的 `HEROES` 表里，**不建 .tres** ——
  建了就会跑进森林那两步选人的卡片列表。`MageData.rig_sprite` 指到分件目录。
- **场景**：`scenes/world/dimension_level.tscn` 是**同一套骨架**，
  `dimension_world.gd` 在 `_ready` 里照 `Dimensions.theme()` 现换地面染色、
  天空/雾、阳光，再沿空地边缘撒一圈摆件（`tools/gen_dimension_props.py` 出的
  仙人掌/珊瑚/泥堆/熔岩/冰锥/云柱/骨堆）。
  **加维度只要往 dimensions.gd 的表里加一行**，不用再手摆 .tscn。
- 玩法是最基础的一版：活满 2 分钟、怪一直刷，时间到小怪退场 = 清空。
  没有 BOSS、没有剧情过场。阶段号沿用 `level.gd` 的那套，HUD 才能共用。
- 森林不走这套：它还是 main.tscn + 两步选人。
- 截图 `docs/dimension_levels.png`（七个维度各一张）。
  自检 `tools/_dimshots.tscn`（七个维度各进一次拍图）、`tests/suites/dimension_flow_test.tscn`。

## 维度主角的专属数值（一个一个装）

森林那套（温度/湿度/精神）是人人都有；**维度主角各有一套自己的数值**，
装在 autoload `HeroStats`（`scripts/core/hero_stats.gd`）。

一个数值只是 0~100 的数，**它怎么影响玩法全在那一个文件里**：

- `_tick_xxx(delta)` —— 每秒怎么变（进维度时按 `Dimensions.hero_sprite(id)` 认主角）
- 钩子：`damage_taken_scale()` / `move_scale()` / `attack_scale()` / `can_attack()`
  —— 分别被 `PlayerEffects`、玩家施法读走
- `HERO_STATS[hero_id]` 里写数值表（名字/颜色/开局值），HUD 左下角
  **原来放温度/湿度/精神的那三个表盘**会自动换成这三条
  （`scripts/ui/hero_gauge.gd`；法师走 `stat_gauge`，两套同一个位置互相顶替）。
  维度主角还会把 `Survival.active` 关掉 —— 那三条是法师的数值。

**加一位主角 = 往 HERO_STATS 加一段 + 写一个 `_tick_xxx()`。**

### 骷髅人（第一个装好的）

| 数值 | 开局 | 规则 |
| --- | --- | --- |
| 骨密度 | 50 | 当护甲用：50 → 减伤 40%，0 → 不减，100 → 减 60%。**但密度越高越脆**：超过 50 后挨打有概率骨折（移速/攻速各 −35%、持续 6 秒、密度掉 15）。骨龄没超标时密度慢慢自己长回硬，超标就开始掉 |
| 骨龄 | 20 | 每秒 +1，**只靠骨刀近战击杀补新骨压回去**（每杀一只 −2）。超过 60 之后移速最多降 25%，骨密度也开始往下掉 |
| 重生 | 0 | 每秒 +3 长肉；满了变**凡人：不能攻击**（自动攻击/E/K/V 全挡），然后自己以每秒 12 腐败回去，再变回骷髅。**Q = 腐坏魔法**（冷却 5s、6 蓝）压掉 22 点，并顺手腐化周围敌人（伤害很低，5 点） |

**两套攻击**（`player_spell_caster.gd`）：

- **够得着（≤2.6 米）→ 骨刀自动砍**：直接打、不走弹体，伤害 ×1.8。
  打死一只 = 换新骨 = 骨龄 −2 **且**骨密度 +6。**只有这种击杀算数。**
- **够不着 → 骨刺**（就是原来法师那套自动普攻）：每放一次骨密度 −1.2。
  远程打死的不换新骨。
- **K = 手动挥骨刀**：**没有技能冷却**，只有 `MELEE_SWING_INTERVAL`（0.15s ÷ 攻速）
  这个挥刀间隔，所以可以一直按着砍；够不着就是空挥（照样播动作，不掉骨密度）。
  手动这一刀**不看法术冷却** —— 丢完骨刺还在转冷却时照样能砍。
  ⚠️ **近战是“以主角为原点的扇形扫击”**（重做过，见文末“月牙弧光删掉 + 近战重做”一节）。
  `player_spell_caster.gd` 的 `MELEE_ARC_HALF_DEGREES = 100°`：正后方打不到、交给骨刺；
  近战**不生成任何独立特效节点**（那道月牙已经删掉了）—— 判定和表现都以主角为原点，跑不偏。
- **近战表现**：`scripts/fx/melee_sweep.gd`（`MeleeSweepFx`）+ `assets/sprites/melee_sweep.png`
  （生成器 `tools/gen_melee_sweep.py`）。贴地的浅色扇形短弧，范围就是近战判定
  （2.6m / 半角 100°）。三条硬约束：① spawn 时 parent 就是主角；② 每帧从主角
  `global_position` 重算 `global_transform`；③ 0.15 秒自己 `queue_free`。
  ⚠️ 别再用“选一个目标、再朝它画一道弧”的写法 —— 那是四轮 bug 的来源。

## 范围圈（SkillRing）曾经是竖着立的 —— 别改回去

`SkillRing` 以前是 `Sprite3D` + 广告牌。**广告牌是竖着朝相机的**，
所以一个圆环只有上半截露在地面之上：看着就是"旁边出现一道很大的弧"；
又因为它待在施法位置不动，主角往前走它就越来越远 ——
表现成"出现一个很大的特效，走远了它不跟着我"。Q 的腐坏圈（半径 4 米）
每 5 秒能放一次，所以还会"打一会又出现"。

现在是 `MeshInstance3D` + 平铺的四边形（绕 X 转 -90°），**躺在地上**。
躺平之后不是广告牌了，所以放大可以直接改 scale（广告牌会丢缩放）。
自检：`tools/_fxlive.tscn`（长时间真打 + 全屏"发白占比"探测，破纪录就存图）、
`tools/_fxcheck.tscn`（数有没有活得太久的节点）。
  ⚠️ **`SWEEP` 必须留 0**：它让弧光在生命周期里绕攻击方向转。自动砍每 0.15 秒
   一刀、弧光活 0.20 秒，所以经常有两道同时在 —— 一旦让它转，早生成的那道
   已经偏了 30 度，看着就是"有个大的在乱跑"（上一版就是这么翻车的）。
   同理 `GROW_FROM/GROW_TO` 别拉太开，两道叠一起时会一大一小很明显。

所以骷髅人的核心取舍是"想保住骨密度就得往怪堆里钻"。

> ⚠️ **K 键是共用的**：法师的 K 是"放掉出战格里那张普通卷轴"（见上一条）。
> `skills.gd` 里判断 `not HeroStats.has_melee()` 才放卷轴 —— 也就是说
> **有手动近战的主角，K 会被骨刀接管**。以后再来一位手动技能的主角，
> 这里要么再排个优先级，要么给他单独一个键。

法师那三条（温度/湿度/精神）**维度主角不显示也不用**：
`dimension_world.gd` 会把 `Survival.active` 关掉（连 `push` 也一起关，
免得数值背地里漂、玩家看不见却照吃惩罚），左下角那排表盘换成主角自己的三条。

自检 `tests/suites/skeleton_test.tscn`（30 项：减伤曲线、骨折、骨龄、凡人的攻守切换，
其中最后两项是端到端 —— 贴脸放一只怪，凡人时它一滴血不掉，变回来立刻开始掉）。

## 上轮踩过的两个坑（别重蹈）

- `TextureRect` 要**先设 `expand_mode = EXPAND_IGNORE_SIZE`，再设 `size`**；
  顺序反了会被贴图最小尺寸（64×64）顶住，怎么缩都缩不小。图标溢出格子就是这个原因。
- 用 `python3 - <<'PY'` 改 .gd 文件时，嵌套三引号容易出语法错误导致整段没写进去。
  改文件优先用 `apply_patch`。

## 怎么验证

```bash
cd /Users/Admin/Documents/codex_game
# 跑起来没报错
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . res://scenes/town/town.tscn --quit-after 120 2>&1 | grep -iE "SCRIPT ERROR|ERROR:"
# 拍背包截图（写 docs/bag_case.png）
/Applications/Godot.app/Contents/MacOS/Godot --path . tools/_bag.tscn
```

## 一条硬规矩

**截图进对话前先压到小尺寸**（几百 KB 以内）。上一轮就是全尺寸 PNG 一张张攒进历史，
最后把上下文撑爆、整个对话报废。要贴图先缩，或者只把关键区域裁剪放大。

## 2026-10-10 第二轮：月牙弧光“删掉 + 近战重做”（扇形扫击）

**背景**：用户报“向右攻击会在左边/角色背面出现一个很大的月牙，不跟着人走，打一会又出现”，
共四轮。前四次修法（斩击 `SWEEP`、空挥方向、“谁近打谁”改前方锥、`SkillRing` 贴地）都没解决；
用户最新反馈是“**还是会在远处出现**”，并要求：删掉这个特效、近战也删掉、重做。

**这一轮的做法（删掉重做，顺便二分定位）**：

- **删掉**：`scripts/fx/slash_fx.gd`、`assets/sprites/slash.png`、`tools/gen_slash_fx.py`、
  `tools/_slash.*`。斩击弧光这个特效从此在仓库里不存在。
- **重做近战**（`scripts/player/player_spell_caster.gd`）：
  - 不再“挑一个目标 + 朝它画一道 2.6m 月牙”，改成一次**扇形扫击**：以主角为圆心、
    朝 `_facing`、半径 `MELEE_RANGE = 2.6`、半角 `MELEE_ARC_HALF_DEGREES = 100°`，
    范围内敌人**全部**吃一刀（`_melee_sweep()`）。
  - **不生成任何独立特效节点**：只有挥臂动作 / 受击闪白 / 飘字 / 震屏。
    判定和表现都以主角自己为原点，没有任何东西有理由出现在远处。
  - 只要扇形里有目标就 `return`（哪怕挥刀间隔还没到）—— 不然挥刀间隔里会漏一根骨刺，
    它那个长冷却反过来把骨刀卡成 1 秒一刀（这条踩过）。
  - K 与自动挥刀共用 `_melee_swing()`；正后方（180°）打不到，交给骨刺。
  - 弹体自动施法仍是“瞄准锥内最近 > 全场最近”（`AIM_CONE_DEGREES = 100°`）。

**F10 调试键（这次一定要用上）**：`player.gd` 的 `_dump_suspect_fx()`。
游戏里按 **F10**：日志会打出场上所有“漂浮在关卡根节点下的 3D 特效节点”
（类型 / 世界坐标 / 离主角多远 / 缩放 / 分组），并把 >4m 的标成游离节点。
**如果重做后“远处的大特效”还在，按 F10 把那段日志贴出来** —— 它会直接指出那是哪个
节点、谁生成的（扩散圈？幻影？飘字？道具？），不用再猜。

**自检** `tests/suites/melee_combat_test.tscn`（10 项；进沙漠、主角原地朝 +X）：

| 检查 | 内容 |
| --- | --- |
| A | 前方 2.4m + 背后 2.0m 各一只：自动近战挥刀 7 次、只砍前方，背后那只一滴血不掉 |
| B | 直接扫一次：侧面 90° 的怪被扫到（半角 100° 覆盖侧面） |
| C | 直接扫一次：正后方 2.0m 的怪不掉血 |
| D | 清场后按 K 空挥：不报错、不生成任何节点 |
| E | 全程 `fx_slash` 组为空；没有新生的 >5m 游离 3D 节点 |
| F | F10 调试键不报错（FX DUMP 打到日志里） |

回归：`_skeleton` 48（改动：空挥那条从“必须有弧光”改成“不许有节点 + 打不到范围外”）、
`_dim` 15、`_prog` 4、`_shop` 20，全 0 FAIL；七个场景 0 SCRIPT ERROR；
`_fxlive` 25 秒实战 soak 0 错误、每 30 帧都报“没有特效”。

**实测确认（用户，2026-10-10）**：用户按 F10 反馈两段日志 —— 第一段 `fx_slash=0`、
共 0 个浮动节点；第二段只有 1 个 `Label3D`（距主角 7.14m），那是远程骨刺打到远处
小怪留下的**伤害飘字**（0.65 秒淡出、约 0.3m 高），不是特效。用户原话：**“没有出现”**。
→ 结论：**那道月牙弧光就是元凶**，删掉 + 重做后现象消失。

**近战表现已补上（用户选了“加”）**：`scripts/fx/melee_sweep.gd` 的 `MeleeSweepFx` ——
贴地浅色扇形短弧，锚在主角身下、每帧重算 `global_transform`、0.15 秒自释放；
颜色跟随元素 tint（无属性用骨白）。贴图生成器 `tools/gen_melee_sweep.py`。

验证（两类，都不靠人眼）：

- `tests/suites/melee_combat_test.tscn` 的 G 组 4 项：表现真的出现过（防空验证）、始终挂在主角身下
  （越权 0 次）、离主角始终 <3m（实测最远 0.07m）、0.25 秒内自释放（实测最长 153ms）。
- `tools/_sweepdir.tscn`：**方向感知**自检 —— 俯视相机分别朝 +X / -X / -Z 挥一刀，
  量亮像素质心与“攻击方向 2m 处”投影点的偏差：三次都 ~25px 且方向正确。
  每次的图存在 `res://build/_probe/sweep_dir_*.png`，可人肉抽查（build/ 不进 git）。
2. **永远不要**回到“选一个目标、再朝它画一道弧”的写法 —— 四轮 bug 都是它。
---

## 2026-10-11 海洋维度 · 鲨鱼娘（第二个做完整的维度主角）

用户要求"一个一个给不同维度的主角加数值和技能"，这轮做的是**海洋**。

- 主角换成 **鲨鱼娘**（`HEROES["ocean"]`：`sprite = "shark"`，水属性，潮涌弹）。
- 三条专属数值（`hero_stats.gd` 的 `HERO_STATS["shark"]` + `_tick_shark()`），安全区都是 50 ± 15：
  - **含氧量**：游动 +4/s、站着 −2.6/s（看玩家速度比例）；过低 → 移速/攻速最多 −35% + **屏幕来回扭曲**；
    过高 → **气泡病**，每秒最多掉 2.5 血。
  - **水温**：参考森林的温度；**低 → 含氧量掉得慢、高 → 掉得快**；过高还会把施法冷却拉到 ×2 并掉血，
    过低则移速 −35% / 攻速 −30%。
  - **酸碱度**：过酸、过碱**都**掉血（最多 3/s）；喷酸怪的酸液 −8/发，Q +12。
- **Q = 增压加氧**：含氧量 +30，同时酸碱度 +12（CO₂ 被过度驱散 → 往碱侧走）。冷却 6s、蓝耗 6。
- 新增专属小怪 **喷酸怪**（`scenes/enemies/acid_spitter.tscn`，复用哥布林的"保持距离 + 扔东西"骨架）
  + 酸液弹（`acid_flask.tscn` 根节点 `acid_amount = 8.0`）。挂法：维度表的 `theme.scenes` 加一行，
  `dimension_level.gd` 会把它追加进刷怪池。
- 缺氧的**屏幕扭曲**：`scripts/ui/dizzy_overlay.gd`（全屏 ColorRect + `hint_screen_texture` shader，
  **不需要美术资源**；layer 0 = 只扭 3D、不扭 HUD），由 `hud.gd` 每帧喂 `HeroStats.dizzy_amount()`。
- 美术（都是代码生成的，规格已写进 `docs/美术标准.md`）：鲨鱼娘分件（`gen_dimension_heroes.py` 的
  `CHARS["shark"]`）、喷酸怪 + 酸液弹（`gen_art_pixel.py` 的 `acid_spitter()` / `acid_flask()`）。
  玩法写进 `docs/游戏说明.md` 第九节。
- 自检：`tests/suites/shark_test.tscn`（34 项：三条数值与耦合、Q、酸液、元素推水温、缺氧后果、海洋真的刷出喷酸怪）。

**加下一个维度主角的标准步骤**（照着鲨鱼娘抄）：

1. `hero_stats.gd` 的 `HERO_STATS` 加一段（id / label / color / start / band）+ 写 `_tick_xxx()`；
2. 数值后果挂到 `move_scale()` / `attack_scale()` / `can_attack()` / `status_text()` /
   `cast_cooldown_scale()` 这几个钩子上（玩家和施法只读钩子，不自己写公式）；
3. 有专属技能就写一个 `cast_xxx()`，并挂进 `_process()` 里 `hero_skill` 的 `match hero_id` 分发；
4. `dimensions.gd`：改 `ALL` 里的 hero 名 + `HEROES` 里的 name/sprite/法术；
5. 专属小怪/机关写进该维度 `theme.scenes`（`dimension_level.gd` 自动追加）；
6. 美术：往 `gen_dimension_heroes.py` 的 `CHARS` 加一段分件 + 需要的新怪/弹体加到 `gen_art_pixel.py`，
   并同步 `docs/美术标准.md`；玩法同步 `docs/游戏说明.md`；
7. 自检：抄 `tests/suites/shark_test.gd` 写一个 `tools/_<维度>.tscn`，跑完之后再跑一遍全部自检 + 七个场景。

---

## 2026-10-11 修两个海洋 bug（用户实测报的）

1. **含氧量不动**：`hero_stats.gd` 的 `_process` 里 tick 分发只写了 `"skeleton"`，
   `_tick_shark()` 从来没被调用过 —— 而当时的自检是**直接调 `_tick_shark()`**，所以全绿也发现不了。
   修法：tick 的 `match hero_id` 里补 `"shark": _tick_shark(delta)`。
   ⚠️ **写数值自检一定要有一条走真实帧/真实场景的集成检查**，只调私有函数等于没测。
2. **死后重开被丢回森林**：`death_screen._respawn()` 写死了 `res://scenes/main.tscn`；
   而且 `HeroStats.setup()` 只有维度菜单会调（死亡重开不经过菜单），主角数值会留着上一局的。
   修法：
   - `dimensions.gd` 新增 `level_scene()`（森林 → `main.tscn`，其余维度 → `dimension_level.tscn`），
     `death_screen` 改读它；
   - `dimension_level.gd._ready()` 自己认主角（`Mage.set_hero()` + `HeroStats.setup()`），
     于是"选维度 / 死亡重开 / 读档 / 直接跑场景"四条路都对。

自检加固：`tests/suites/shark_test.tscn` 的集成段改成**直接实例化海洋关卡 + 把刷怪间隔调到 0.5s**，
新增 4 项：关卡自己认对 HeroStats / Mage、真实帧里含氧量会变、刷怪池里真有喷酸怪、
重开本关的场景路由（海洋→维度关卡、森林→main）。现在 **43 项全 PASS**。

---

## 2026-10-11 出包 + 玩法教学

- Windows exe 导出成功：`build/windows/MageOdyssey.exe`（**单文件、pck 内嵌**，约 113MB）。
  命令：`Godot --headless --path . --export-release "Windows Desktop"`；导出模板 4.7.2.stable 已装。
  导出日志 0 error / warning，新内容（鲨鱼娘分件、喷酸怪 + 酸液弹、缺氧扭曲 shader）都在包里。
- 新增 `docs/玩法教学.md`：给玩家的**一页版**教学（操作 + 三个维度的核心机制 + 通用技巧）。
  工程向的详细说明在 `docs/游戏说明.md`，关卡设计用的在 `docs/关卡设计手册.md`。

---

## 2026-10-13 污地维度 · 泥人（第三个做完整的维度主角）

用户在"接手工作区"后选定**继续一个一个做维度主角**，这轮做的是**污地**。

- 主角是**泥人**（`HEROES["swamp"]`：`sprite = "mud"`，水属性，泥浆弹）。分件美术早就生成好了，这轮没动美术。
- 三条专属数值（`hero_stats.gd` 的 `HERO_STATS["mud"]` + `_tick_mud()`）：
  - **泥量**：**可再生的第二条血**。挨打先扣泥（1 点伤害 = 1.5 泥），泥光了才漏到血；
    **击杀吞噬**补泥（≤4m **+10**、远处 **+4**），每秒自然风干 −1.2。泥越厚减伤越高（最多 **30%**）、但走得越慢（最多 **−28%**）。
  - **湿度**（50 ± 15）：水属性命中加湿、火属性烤干；**干裂**（太低）会额外碎泥 + 攻速 −30%、
    **稀泥**（太高）减伤砍半 + 移速 −20%。**两头都罚**，和海洋的酸碱度同一套手感。
  - **养分**：每杀一只 +6、每秒发酵 −2。**攻速最多 +40%，但 ≥60 会"发酵放热"把泥额外烤干** —— 输出与生存的兑换券。
- **Q = 泥沼吞噬**：冷却 6s、蓝耗 6、**前置养分 ≥20**；泥量 +25，脚下 4m 摊一圈泥沼：
  范围内敌人 8 伤害 + **减速到 45%**（2.5s），每吸到一只额外 +3 泥；代价是 −20 养分。
- 新增基础设施（两处，别的维度也能用）：
  - `GameState.damage_player()` 现在先过 `HeroStats.absorb_damage()` —— 主角可以拿"自己的资源"扛刀。
  - `EnemyBase.apply_slow(scale, duration)` + `_apply_slow()`：**只压平水平速度**，子类各自写的移动逻辑一个字没改。
- `dimensions.gd`：污地的 `theme.enemies` 加 `FIRE`（不然湿度只能被水推高，"烤干"那侧是死的），文案更新。
- HUD 的 Q 状态行做了通用化（`HeroStats.has_skill() / skill_name() / skill_cooldown_left()`），
  现在鲨鱼娘的 Q 也会显示；骷髅人的 `K 骨刀` 提示照旧。
- 文档：`docs/游戏说明.md` 第十节、`docs/关卡设计手册.md` 2.4 / 6.3 / 第 8 节、`docs/玩法教学.md` 都补了泥人。
- 自检：`tests/suites/swamp_test.tscn`（**46 项全 PASS**：吸收曲线、干湿两头、养分烤干、Q 与减速、
  真实污地关卡里认主角 / 泥量在真实帧里会变 / Q 真打得到且挂上减速）。

回归：`_skeleton` 48、`_shark` 43、`_dim` 15、`_shop` 20、`_melee` 14、`_prog` 4、`_swamp` 46，全 0 FAIL；
场景冒烟 0 SCRIPT ERROR（**无渲染 headless 下截图落盘会报 `save_png on null`，属正常，不是逻辑失败**）。

**下一个维度**：还剩 火山·火焰人 / 冰川·冰人（天空 · 鸟人后来做了；地下城按用户要求删掉了），
步骤见上面 2026-10-11 那节的「加下一个维度主角的标准步骤」。

---

## 2026-10-14 文档全面刷新（去掉"森林/精灵时期"的老设定）+ 沼泽改名污地

用户指出几份文档还停在"只有森林和精灵"那会儿，并要把「沼泽」改成「污地」。这轮做了两件事。

**一、把老设定改对**（都是与现状矛盾的描述，不是历史记录）：

- `README.md`：开头不再是"骨架工程"，改成"九维度、每位主角一套数值"；操作表补全成当前键位。
- `docs/游戏说明.md`（"当前版本"）：§2.1 从"进游戏直接就是第一关"改成"**先从维度界面选维度**"；操作表补上 **X/C/V/E/K/Q**；§2.2/§2.3/§2.4 的"选法师 / 回主菜单"改成"选维度 / 回维度界面"；§九 标注**只适用于森林**；原来两个主角段落（海洋/污地）编号与前面撞号，重编为 **十二 / 十三**；场景一览补上"维度界面 / 维度关卡"，"已经能玩"补上"选维度 + 四位做完整的主角"。
- `docs/精灵与骷髅人机制.md`：标题改成"**维度主角机制文档 · 精灵 / 骷髅人 / 鲨鱼娘 / 泥人**"，补上鲨鱼娘（§4）与泥人（§5）两节，附录顺延到 §6/§7/§8；键位表"空格闪避"改成 **Shift**。
- 键位口径统一：**闪避 = Shift、交互 = F**（`project.godot` 是唯一事实来源）。`docs/关卡设计手册.md`、`docs/玩法教学.md` 里写"空格闪避"的地方全部改掉。
- 游戏里点名的老名字也改了：暂停菜单、死亡结算的按钮从"回主菜单"改成"**回维度界面**"（路由本来就已经指过去了，只有标签没跟上）。
- `project.godot` 的 `config/description`、`dimensions.gd` 顶部注释（原写"现在只有森林是真做过的"）一并更新。

**二、沼泽 → 污地**：所有面向玩家的中文（维度名 `dimensions.gd` 的 `name`、文档、注释、自检标签）都改成「污地」。
**内部 id 仍是 `"swamp"`**（`HEROES["swamp"]`、`_swamp.tscn`）—— 存档存的是 id，改了会让老存档认不出维度；展示名和 id 本来就是分开的（`id: "ocean"` 的主角是鲨鱼娘）。`docs/精灵与骷髅人机制.md` 的文件名也保留，免得飞书那边按文件名建的文档对不上。

回归：`_skeleton` 48 / `_shark` 43 / `_swamp` 46 / `_dim` 15 / `_shop` 20 / `_melee` 14 / `_prog` 4，全 0 FAIL；五个场景冒烟 0 SCRIPT ERROR。

---

## 2026-10-21 删除地下城维度 + 鸟人（天空）做完整

用户要求：删掉地下城，然后把鸟人做完整。

**一、删除地下城维度**：

- `dimensions.gd`：`ALL` 里的 dungeon 行 + `HEROES["dungeon"]` 都删了；现在 **8 个维度**（森林 / 沙漠 / 海洋 / 污地 / 火山 / 冰川 / 天空 / 圣殿锁着）。
- 美术/生成器：删掉 `assets/sprites/parts/rat/`、`props/bone_pile.png`，并从 `gen_dimension_heroes.py` / `gen_dimension_props.py` 移掉对应条目（重新生成不会再把它带回来）。
- 测试：`_dim` 改成 8 个维度 + 加一条"地下城已删除"；`_dimshots` 的 IDS 去掉 dungeon。文档里的名单/数量同步。

**二、鸟人（天空）**：第四个做完整的维度主角，核心是**高度滑杆**。

- 三数值：**翼力 / 高度 / 气流**。
  - 翼力：扇翅（移动）与每次出手都耗、低速滑翔才回；见底会**坠落 2.5s**（不能攻击）。
  - 高度：自然下沉、扇翅抬升。**高 = 挨打少但打不动；低 = 打得狠但挨得疼**（减伤 −45% ↔ 增伤 +40%）。
  - 气流：风属性往上托、秘法往下压，直接改高度的下沉速度。
- **Q 俯冲**：高度 −30、3.5m 一圈 12 伤害 + 击退，4s 内攻速 +30% / 伤害 +20%；花 15 翼力。
- 新钩子：`HeroStats.damage_scale()`（接进 `PlayerEffects.damage_scale()`）。锚定高度：`HeroStats.flight_height()` 把高度映射到 **0.15~3.6 世界单位**，`player.gd` 每帧抬 `Rig` 并加浮动，`Shadow` 随高度缩小/变淡，`character_rig.set_floating()` 给悬空姿势；弹体只抬贴图（`set_visual_height`），碰撞留在地面，避免高度差打空。
- 自检 `tools/_sky.tscn` **55 项**：三数值、扇翅/滑翔、高度风险收益、气流耦合、坠落、Q、真实关卡集成 + 分件抬升。

回归：`_skeleton` 48 / `_shark` 43 / `_swamp` 46 / `_sky` 55 / `_dim` 16 / `_shop` 20 / `_melee` 14 / `_prog` 4，全 0 FAIL；五个场景冒烟 0 SCRIPT ERROR。

**还剩的维度**：火山·火焰人 / 冰川·冰人（天空 · 鸟人后来按用户要求删掉了，见下一节）。

---

## 2026-11-11 删除天空维度（鸟人）

用户要求把鸟人删掉，确认范围是**整个「天空」维度一起删**（不是只回退专属玩法或悬空表现）。

- `dimensions.gd`：`ALL` 里的 sky 行 + `HEROES["sky"]` 都删了；现在 **7 个维度**（森林 / 沙漠 / 海洋 / 污地 / 火山 / 冰川 / 圣殿锁着），可玩 6 个。
- 鸟人的专属玩法整段移除（`hero_stats.gd` 的 `HERO_STATS["bird"]`、翼力/高度/气流、`_tick_bird`、Q 俯冲、伤害倍率钩子、状态文本、存档字段）。
- 悬空表现一并回滚：`player.gd` 的 Rig 抬升 / 影子缩放 / 浮动、`character_rig.set_floating()`、`magic_projectile.set_visual_height()`、`player_spell_caster` 的 `note_attack()` 与贴图抬高。`PlayerEffects.damage_scale()` 恢复成纯状态倍率。
- 美术/生成器：删掉 `assets/sprites/parts/bird/`、天空专属摆件 `props/cloud_pillar.png`，并从 `gen_dimension_heroes.py` / `gen_dimension_props.py` 移掉对应条目。
- 测试：删掉 `tools/_sky.*`；`_dim` 改成 7 个维度并新增「天空维度已删除」断言（现 17 项）；`_dimshots` 的 IDS 去掉 sky。
- 文档：README / 游戏说明 / 玩法教学 / 关卡设计手册 / 维度主角机制 里所有鸟人与天空维度段落、数量、名单同步。

回归：`_skeleton` 48 / `_shark` 43 / `_swamp` 46 / `_dim` 17 / `_shop` 20 / `_melee` 14 / `_prog` 4，全 0 FAIL；四个场景冒烟 0 SCRIPT ERROR（headless 截图落盘仍会报 `save_png on null`，属正常）。

**还剩的维度**：火山·火焰人 / 冰川·冰人。

---

## 2026-11-11 《游戏说明》补实机插图 + PDF 重出

用户给了 9 张实机截图，要求放进《游戏说明》。

- 图片放在 `docs/screenshots/`，按章节插入：维度选择（§2.1）、森林实景（§2.1）、HUD 三数值（§三）、冰法师攻击（§五）、背包/法器（§八）、选主法师/祝福（§九）、房间/落叶镇（§十一）。
- **维度选择那张旧截图与当前不符**（还显示天空/地下城、海洋写食人鱼、沼泽未改名），用当前版本重拍替换（现为 7 维度：森林/沙漠/海洋/污地/火山/冰川/圣殿）。
- PDF 转换器补了两处：`![alt](path)` 图片内嵌（base64，自包含 HTML）+ `*` 列表解析（原来只认 `-`，导致列表被压成一行）；列表项加了不拆页。
- 重出 `docs/游戏说明.pdf`：A4 **20 页**，封面 + 可点击目录 + 9 张插图。

---

## 2026-11-11 新增《AI 生图美术规范》

用户指出：让 AI 严格按旧《美术标准》的 64×64 / 锚点 / 像素网格出图不现实。

- 新增 `docs/AI生图美术规范.md`：**只规范美学与形状**（剪影、正面 / 俯视、粗描边、平涂有限色、左上来光、属性配色），**不规定尺寸 / 像素 / 锚点**；硬性要求**透明背景 PNG 或异形成品图**，允许插画 / 卡通 / 矢量感，不要求真像素画。
- 给出通用提示词 + 负面提示词、分资产示例（4 法师 / 4 位维度主角 / 5 类敌人 / 场景道具 / 图标弹体）、透明底不稳定时的品红底兜底、后期压缩流程与验收清单。
- 旧 `docs/美术标准.md` 顶部加了指针：AI 生图用新规范，旧规范只给程序化像素画 / 分件。

---

## 2026-11-16 实装 AI 美术素材（temp_20261111_01）

用户把 `~/Documents/Trae-CN/temp_20261111_01/` 的素材包拿来实装。包内已有 raw / cutout / 64px / rig 分件 + manifest。

- 角色：`wizard_{fire,ice,wind,arcane}` + `hero_{skeleton,shark,mud}` 的 5 件分件（head/torso/arm/leg_l/leg_r）替换 `assets/sprites/parts/...`；`LEG_SPREAD`/`ARM_SPREAD` 从 6/11 改为 **12**（新分件的腿居中画，靠位置分开；素材包 offset=12）。
- 敌人：slime/goblin/beast/acid_spitter 用 64px 单图，pixel_size 0.024/0.026，offset 30；boss_bear 128×88，0.035/41；slime Sprite 节点 y 从 0.5 改为 0（新图脚底贴边，不然悬空）。`boss_mystery` 保留旧图（素材包的 enemy_mystic 是 64px 小图，不适合 110×152 的剧情 BOSS）。
- 道具：`prop_tree`→`pine.png`（圆树 `tree.png` 保留旧图）；rock/bush/well/barrel/fence/signpost 换 64px，pixel_size 按旧世界高度换算（0.0308/0.02/0.0312/0.0183/0.0202/0.0312），offset 30；5 个维度边界道具（cactus/coral/mud_mound/lava_rock/ice_spike）同步，`dimension_world.gd` 改 0.055/offset-2。
- 图标：`icon_skill_fire`→`ui/skill_mage_fire.png`，`icon_skill_heal`→`ui/skill_priest.png`。
- 弹体：`proj_{fire,ice,wind,arcane}` 进 `assets/sprites/`，`magic_projectile.gd` 按属性换贴图（水→冰、暗→秘法），`magic_bolt.tscn` pixel_size 0.016。
- 未实装：`hero_elf`、敌人/BOSS 的 rig 分件（敌人仍是单图）、`icon_spellbook`、菜单 160×220 卡面/头像（包内只有 64px 角色图）。
- 自测：192 PASS（`_skeleton` 48 / `_shark` 43 / `_swamp` 46 / `_dim` 17 / `_shop` 20 / `_melee` 14 / `_prog` 4）；`_dim/_shop` 的 SCRIPT ERROR 仍是 headless `save_png` 预期；城镇冒烟 0 错误。

---

## 2026-11-16 新增可行性研究报告 / 需求规格说明书

- docs/可行性研究报告.md / .docx：8 章（背景 / 市场 / 技术 / 经济 / 运营 / 进度 / 风险 / 结论），含 0.1.0 现状、192 项自检、经济/进度估算与 go/no-go。
- docs/需求规格说明书.md / .docx：17 条 FR、10 条 NFR、DR/IR/AC 与实现状态/差距；含 3D 实验说明。
- Word 含封面、目录域、页眉页脚、表格；打开后右键更新目录域（页码域自动）。
- 用户明确不要 PDF；未生成/未保留新 PDF。

---

## 2026-11-16 美术方向定稿：2D 全身帧动画 15 FPS

- 3D 低模 Demo 只做备选，不进入主线；`docs/3D低模Demo.md` 顶部已标。
- 不做分件 rig / 骨骼 / 3D；角色改为全身帧序列，15 FPS 播放。
- 新 `docs/美术标准.md`（v2）；旧分件规格归档 `docs/美术标准_分件旧版.md`（图标/城镇/BOSS 仍查归档）。
- `docs/AI生图美术规范.md` §7 改为全身帧 / pose sheet；不再要求 5 件分件。
- 15 FPS 是播放帧率，不是每动作 15 张；每个动作 4~6 帧。
- 下一步：先做 fire 的 idle4/walk6/attack5/death6 共 21 帧，做 `FrameActor` 兼容层，替换 CharacterRig 显示层；再批量。

---

## 2026-11-18 调试模式

- `DebugMode` autoload（`scripts/debug/debug_mode.gd`）：输入 **114514** 启用；`F1` 面板；`F2` 重载；`[`/`]` 切换；`Esc` 关闭；启动参数 `-- --debug-code=114514`。
- 12 个场景；切换时按类型 setup：森林火法、维度选主角、城镇/房间/选人重置本局；维度选择不重置。
- 面板打开暂停、关闭恢复原暂停；切换走 `SceneRouter` 淡入淡出。
- 自测 `tests/suites/debug_mode_test` 19 PASS；`_debugswitch` 实测 forest→desert PASS（临时工具已删）。
- 文档 `docs/调试模式.md`，截图 `docs/调试模式.png`。
- 下一步：仍按美术标准 v2 做 fire 的 `FrameActor` 运行时接入。

---

## 2026-11-18 全身帧美术实装（12 角色）

- `player.tscn` 的 Rig 从 `CharacterRig` 换为 `FrameActor`；`player.gd` 的 rig 类型改 `FrameActor`；删掉 7 个分件 Sprite3D。
- 12 角色帧齐（4 法师 / 3 维度主角 / 4 小怪 / BOSS）；源图、管线、验收脚本、预览入库。
- 清理 315 个 `.import-*` 与 `.uid-*` 冲突备份；真实 `.import` 入库。
- `_frametest` 12 通过；全量 **211 PASS**（`_shark` 43、`_dim` 17 恢复；`_dim/_shop` 的 SCRIPT ERROR 仍是 headless `save_png`）。
- 敌人场景仍用静态 `Sprite3D`（帧已就绪），下一步接 `EnemyFrameSprite`；BOSS 同理。
- 实机截图 `docs/帧动画实装.png`；美术预览 `docs/actors_preview.png`。

---

## 2026-11-19 Sylwen 角色包实装

- 包安装到 `assets/sprites/actors/sylwen/`：21 张全身帧 + `rig/`（27 骨 / 22 分件）+ Spine + `godot/` 两路线资源。
- 路线 A：`AnimatedSprite3D` billboard；路线 B：2D 运行时骨架。调试面板新增 **Sylwen 3D / Sylwen 2D** 两个入口（共 14 场景）。
- 路线 B 加了 `scenes/demo/sylwen_2d_view.tscn` 包装：包内 `sylwen_demo2d.tscn` 没有相机，rig 在原点上方，直接跑会看不到。
- 工程默认纹理过滤设为 Nearest（`project.godot` 的 `[rendering]`）。
- 路线 A 的 `sylwen_sprite.tscn` 从 `texture_filter=1` 改为 `0`：Godot 4 里 1 是 Linear，截图验证会糊；包 README 写反了。
- 自测 `_debug` 21；全量 **213 PASS**；截图 `docs/sylwen_3d.png` / `sylwen_2d.png`。
- 尚未把 Sylwen 接成玩家皮肤/新职业；需要的话下一步接。
- 2026-11-19 反馈路线 A 太快：`sylwen_sprite.tscn` 加 `speed_scale = 0.6`（15→9 FPS），路线 B 不变。

---

## 2026-11-20 弹速成长 + 防穿透

- 弹速：`Progression.projectile_speed(base, level)`，1 级用资源基础值，每级 +5%，封顶 **34**；`player_spell_caster.gd` 使用。
- 防穿透：`magic_projectile.gd` 每帧用球体 `cast_motion` + `intersect_shape` 扫掠；`_spent` 防双结算，`body_entered` 只兜底。
- 测试 `tests/suites/projectile_test` 5 PASS（速度/封顶/120 m/s 单帧 12 m 命中）；全量 **218 PASS**。
- 机制文档 `docs/精灵与骷髅人机制.md` 已补弹速规则。

---

## 2026-11-20 Sylwen 新版全身帧 v1

- 新包 `sylwen_sprite_v1`：21 帧 **128×128**（idle4 / walk6 / attack5 / death6），脚底 y=127、中轴 x=64，2px 描边、24 色、无半透明。
- 路线 A 的 21 张根帧 `sylwen_*` 覆盖为新 128 版；`sylwen_sprite.tscn`：`pixel_size=0.015625`、`offset=(0,64)`、`speed_scale=0.6`（9 FPS）、`texture_filter=0`。
- 旧 rig/Spine 保留，**路线 B 仍是旧 64 rig**（新包没有 rig，只有全身帧）。
- 新包整包留档 `assets/sprites/actors/sylwen/sprite_v1/`（frames/README/manifest/preview/src/tools）。
- `docs/sylwen_3d.png` 更新为 v1 截图；`_debug` 21 PASS。
- 飞书同步已完成：游戏说明 / 关卡设计手册 / 精灵与骷髅人机制 / 玩法教学 四篇均已刷新；已删人物（鸟人/鼠人/地下城）不再出现，弹速规则已写入。游戏说明有 2 条图片资源警告（正文已更新，图片如需可单独补）。

---

## 2026-11-21 森林新版决策 + 飞书更新

- 用户定案：删除四位法师与法师祝福整条链；森林只有 **Sylwen**；开局选**一个初始元素微精灵**（火/冰/风/秘法），其余元素在关卡**殿堂**获得。
- **圣殿**不按“其他维度全通”解锁：每个维度终点可进；每通关一个维度获得该维度能力，通关越多圣殿越容易。
- 旧 **2 分钟竞技场退役**，资源保留作日后教学关；森林改为新关卡。
- **K** 手动普攻（无元素、不推三数值）；**J** 单按一次元素攻击、长按自动；两者沿用原升级弹幕；祝福卷轴/魔法书暂不绑键。
- 飞书 4 篇已刷新：旧森林段落保留并标“旧版”，顶部/关卡手册/机制/教学加入 2026-11-21 新版设定；游戏说明有 2 条图片资源警告（正文正常）。
- 代码待实施（按 goal 清单）：删法师祝福链/单元素初始/Sylwen 128 帧接入/K-J/新森林关卡+殿堂/圣殿维度能力/测试与文档。

---

## 2026-11-21 森林重构第一批（代码）

- 删除四位法师、法师祝福链、祝福菜单、TAB 切祝福；`Mage` 改为元素微精灵（初始 + 殿堂 acquired）。
- `main_menu` 改为 4 个元素微精灵选择；开局 → 新森林；旧 blessing_menu/menu_hitboxes 已删除。
- Sylwen 128×128 帧 `sylwen_player` 接入 `FrameActor`；森林玩家换 Sylwen，维度主角不变。
- K 手动普攻 `basic_bolt`（无元素/不推三数值）；J 单按/长按元素攻击（初始元素、推三数值）；E 书森林禁用；祝福卷轴不触发。
- 新森林 `scenes/forest/forest_level.tscn` + `forest_level.gd`：4 个元素殿堂、圣殿门、敌人；旧 `main.tscn` 保留为 debug/教学。
- `Dimensions.level_scene` forest → 新森林；debug 14 场景（forest/arena）。
- 测试 **218 PASS** + `_forestshot` **7 PASS**（新森林/K-J）；截图 `docs/森林新版.png`。
- 待续：圣殿维度能力/难度、四殿堂加护的战斗效果、其他维度终点、完整森林地图/护法者、HUD/文档/飞书收尾。

---

## 2026-11-21 圣殿维度能力/难度（第二批）

- 新增 `TempleProgress` autoload：记录 6 个维度通关、维度能力、圣殿 BOSS 强度；独立存 `user://temple_progress.json`，切维度不丢。
- 维度能力：森林 +20 生命、沙漠 +12% 伤害、海洋 +10% 攻速、污地 −12% 受伤、火山 +15% 伤害、冰川 +10% 攻速。
- 圣殿 BOSS 强度 = 1.0 +（6 − 已通关维度数）× 0.12；通关越多越弱；当前 BOSS 用森林巨熊占位。
- 森林/其他维度终点都有 `TempleGate`；通用维度清空后自动生成；进入保留来源维度的主角/操作（森林 Sylwen K/J，其他维度原机制）。
- 新增 `scenes/temple/temple.tscn` + `temple_level.gd`；HUD 显示“圣殿”、BOSS 血条、森林来源仍显示 J/K。
- 测试 **229 PASS**（含 `_temple` 11）+ `_forestshot` 7；截图 `docs/圣殿.png`；飞书 4 篇已刷新。
- 待续：专属圣殿 BOSS/结局、四殿堂加护深化、完整森林地图/护法者、其他维度内容、文档收尾。

---

## 2026-11-21 森林地图/圣殿结局（第三批）

- 新森林：南北两片森林 + 中央河/魔法桥 + 四座元素殿堂 + 顶部圣殿门；玩家从南侧进入。
- 圣殿：击杀 BOSS 显示“圣殿 · 通关”面板（可回维度界面），记录 `temple_cleared`；保留来源主角/操作。
- `_temple` **12 PASS**；全量 **230 PASS**；`_forestshot` 7；截图 `docs/森林新版.png`、`docs/圣殿.png`。
- 目标核心完成；剩余可选：护法者/隐藏区、专属圣殿 BOSS、四殿堂更深效果、其他维度内容、旧竞技场教学关。

---

## 2026-11-21 键位/长按/按图地图（第四批）

- 键位：恢复 N、力量 M、原 V 技能 I；HUD 标签同步为 N/M/I/J。
- **K 长按自动普攻**；**J 单按/长按自动元素攻击**；测试各验证至少 2 次施放。
- 按 `森林.docx` 的俯视图重排森林：左右两片森林、中央竖向水道 + 两座横桥、左侧（西南）出生、顶部两处红色护法者祭坛 + 圣殿门、四殿堂分列两岸。
- 新增护法者祭坛/隐藏宝箱交互提示；地图原图 `docs/forest_doc_map.png`，实现俯视图 `docs/forest_map_ingame.png`。
- 测试 **230 PASS** + `_forestshot` **12 PASS**；飞书 4 篇已刷新（游戏说明仍有 2 条图片资源警告，正文正常）。
- 待续：护法者战斗、专属圣殿 BOSS、四殿堂更深效果、完整白路径/树墙碰撞。
- **地形化修正**：森林改为 200×96 横向真实地形；深绿森林底 + 按图生成的白路/蓝色河面/木桥/边缘树墙；碰撞按图生成，玩家只能走白路与桥，不再贴图。出生在左、圣殿在右；整体从“圈”改为“横向长方形 + 曲折路”。
- 全量 **230 PASS** + `_forestshot` **12 PASS**；新截图 `docs/森林新版.png`、`docs/forest_map_ingame.png`。
- 素材修正：河道宽度减半；绿色区改回 `assets/sprites/ground.png` 草地并种 `scenes/props/tree.tscn` 树；黄色路面用素材库已有的 `assets/sprites/path.png` 土路。
- 过渡细化：`forest_ground.gdshader` 把文档图当遮罩，在草地/土路之间平滑混合；河道/木桥改为整块几何，不再是瓦片；树密度提高。
- 颜色修正：地面着色器去掉 `unshaded`，改受光照；草地压深、土路压成深棕（grass ×0.42/0.52/0.36，dirt ×0.58/0.48/0.34），不再发白。
- **加护切换**：TAB 在初始 + 殿堂加护之间循环；HUD/玩家/施法器读取 active；存档记录 active_index。
- **森林可进入**：绿色区不再生成挡墙，只挡河道；树保留碰撞；玩家不再容易卡在路缘。
- **刷怪**：初始 10 只，每 3 秒补 2 只，上限 28。
- 测试 **230 PASS** + `_forestshot` **14 PASS**。



- 全量 **230 PASS** + `_forestshot` **12 PASS**；截图同步更新。














---

## 2026-11-21 AI 法杖版落地（拼装）

- 用用户提供的第 2 张 AI 图切出 21 帧（idle 4 / walk 6 / attack 5 / death 6），替换 assets/sprites/actors/sylwen_player/。
- 用第 3 张右侧 2x2 切出四元素微精灵，替换 assets/sprites/ui/portrait_fire/ice/wind/arcane.png（96x96）。
- 更新 docs/sylwen_pose_sheet_reference.png（768x512 法杖版）、docs/森林新版.png 与美术标准/AI 规范中的旧书版说明。
- 游戏内 HUD 头像已变为火微精灵；Sylwen 法杖版在森林中正常显示。
- 全量 230 PASS + _forestshot 14 PASS。

---

## 2026-11-21 Walk 强制 6 帧循环

- walk 行改为强制交替步态：0 接触 A、1 下沉 A、2 过腿 A、3 接触 B、4 下沉 B、5 过腿 B；0/3、1/4、2/5 左右镜像，5 接回 0。
- 每帧至少一条腿位置变化；至少一只脚离地 8~12px（最终 128）；身体上下 2px；禁止 6 张重复/只迈一条腿。
- AI Prompt、负面词、验收清单、参考图说明同步；参考图的 walk 行明确标为失败示例，不要照抄。
- 当前游戏内 walk 仍是旧帧，需按新标准重新生成后替换。
- 第三张去阴影版已落地：21 帧替换 assets/sprites/actors/sylwen_player/；walk 6 帧来自该版；JPEG 白边残留少量白点，128 缩图可接受。



---

## 2026-11-23 怪物逐帧实装

- 哥布林/喷酸怪/魔兽/森林巨熊/？？？ 换成 AnimatedSprite3D，帧资源 assets/sprites/monsters/。
- 巨熊 special_slam 已接；special_roar 缺图，基类回退 core attack；史莱姆仍用旧静态 enemy.png。
- EnemyBase 增加 monster_id、SpriteFrames 构建、idle/move/attack/hurt/death/spawn 状态播放，保留数值/碰撞/掉落/闪白。
- 全量 230 PASS；展示图 docs/monsters_ingame.png。

## 2026-11-23 怪物帧补全

- 从 monster_frames_transparent.zip 覆盖全套 172 帧；史莱姆 28 帧、巨熊 special_roar 6 帧补齐。
- 全量 230 PASS；展示图 docs/monsters_ingame.png。

## 2026-11-23 UI 美术标准

- 新增 docs/UI美术标准.md：8 类界面、UI Kit、配色/字体/9-slice/状态/命名/验收。
- 新增 docs/ui_wireframes/ 10 张 1600×900 线框（HUD 精确坐标）。
- 本轮只出标准/线框，不改 UI 代码。

## 2026-11-23 UI Kit 实装

- assets/ui/ 85 件套接入；UITheme/UIBar 统一 9-slice 与动态条。
- 主菜单/维度/暂停/死亡/对话/魔法铺/背包/HUD 全部换新 UI。
- 逐屏截图 docs/ui_screens/；全量 230 PASS，怪物契约 298 PASS。

## 2026-11-23 UI 反馈修正

- 加护卡：外层卡框 + 内层深色内容面板；修文字裁切/低对比。
- 维度卡 300×120、字号 16；修两行溢出。
- HUD 删除 vignette 暗角。

## 2026-11-23 UI 细节修正

- 按钮 alignment 统一居中（UITheme.apply_button）。
- 维度卡 300×112、间距收紧，继续游戏不再挤到屏幕底。
- 小地图 TextureRect 内缩 14px、尺寸 140，完整落在金框内。

## 2026-11-23 按钮与小地图二次修正

- UITheme.apply_button 用 UILabel 落上平面居中；set_button_text 兼容动态文字。
- 小地图相机按 level.minimap_bounds() 夹取；玩家点相对偏移。
- minimap_frame_clear.png 中心透明，地图铺满 168。

## 2026-11-25 待修（用户要求新开对话）

当前 commit: a6b5392（已 push，main；仅 tools/feishu_sync.py 未跟踪）。

### 1. 维度卡种族行仍偏左
- 文件: scripts/ui/dimension_menu.gd 的 _entry()
- 现状: b.text = "%s\n%s" % [name, hero]，随后 UITheme.apply_button() 把 Button 文本搬进一个 UILabel（horizontal_alignment=CENTER）。
- 现象: 维度名“森林”居中，种族“精灵”仍左偏。
- 修复建议: 不要依赖单个 Label 的多行；改成两个独立 Label（name_label / race_label），都 set_anchors_preset(FULL_RECT)，offset_left=8、offset_right=-8，horizontal_alignment=CENTER；name 放在上平面偏上，race 放下面，各自独立居中。b.text 留空。锁定态同样适用。

### 2. 小地图下半透明
- 文件: scripts/ui/hud.gd 的 _build_minimap()
- 现状: _minimap_rect 铺满 168，minimap_frame_clear.png 中心透明；SubViewport transparent_bg = true；相机夹取 + 玩家点偏移已做。
- 现象: 小地图下半透明，直接露出场景里的树；地图只渲染上半。
- 修复建议: 至少 vp.transparent_bg = false 并给 SubViewport/地图层一个不透明背景色；更彻底的是不用透明 3D SubViewport，改 2D 地图纹理或加一块覆盖地图范围的 3D 背景平面。不要只改金框或 inset。

### 测试
- 全量 230 PASS；怪物契约 298 PASS；_forestshot 16 PASS；_mapedge 截图工具存在。
- 用户明确: 新开一个对话，不是子代理。


### 2026-11-25 本轮已做
- 维度卡改为两个独立 Label（name / race），都 full-rect + horizontal center，种族行已居中。
- 小地图 SubViewport transparent_bg=false，底半不再透明（变深色底），但还需要把底半变成地图内容；新对话继续。
- session_control new 返回 ok=false：当前 Web GUI 会话未绑定微信，无法自动新开；请在 Web GUI 用“新建对话”按钮。

---

## 2026-11-25 接手：小地图黑底 + 维度卡底图（两个待修都清了）

上一轮列的两条待修，这轮都修完了，原因和上一轮的猜测**不是同一个**。

### 1. 小地图「下半透明 / 只渲染上半 / 变纯黑」= 边界矩形写错

- 真因：森林地形是**以原点为中心**的 200×96（x ∈ [-100,100]、z ∈ [-48,48]，见
  `forest_level.gd` 的 `HALF`、`_build_ground`），但 `minimap_bounds()` 返回的是
  `Rect2(Vector2.ZERO, WORLD)`，也就是把地图当成从 (0,0) 铺到 (200,96)。
  于是相机被夹到"地图外"那一半 —— 正交窗口 92 单位有一半落在地形之外，
  那就是背景色（`transparent_bg=false` 之后看到的是纯黑，之前是透明透出场景）。
  **所以 `transparent_bg` 只是把"透出树"换成了"黑色"，正主一直是边界矩形。**
- 修法：
  - `forest_level.minimap_bounds()` → `Rect2(-WORLD * 0.5, WORLD)`。
  - `hud.gd` 不再内置"森林 200×96"当兜底（这正是坑的来源）：关卡不声明就**不夹**，
    跟着主角走；声明了就按声明夹。
  - 顺手：关卡比默认视野小时把正交视野收窄（`MINIMAP_VIEW = 92`，留 24 单位给边缘摆件），
    小地图不会大半是空地。
- 自检：`tests/suites/forest_level_test.gd` 新增 6 项（矩形居中/等于地形/SubViewport 不透明/
  四个角上相机都不出界）。**这是端到端**的：真关卡 + 真 HUD + 真 `_process`。

### 2. 维度卡：种族行已经居中，但底图是错的（顺带修掉）

- 上一轮把种族行拆成独立 Label 已经居中（这轮 1px 内验证过）。真正让它"看着歪"的是**卡底**：
  `UITheme.apply_button(b, "secondary")` 用的是 `buttons/secondary_*.png` —— 160×64 的拟物图，
  **上半是平面，下半 24 行是透明 + 一条洋红高光线**。9-slice 拉到 112 高时中间那段透明被拉伸，
  卡面下方多出一条悬空的斜边，种族行正好压在斜边上。
- 修法：新增 `UITheme.card_button(state, tint)` / `apply_card_button(b, tint)`，
  底图换成 `kit/panel_small.png`（128×128 纯面板，内部均匀，四角金菱），五态齐全、按维度色微调。
  维度卡两行字改成 18 号 / 13 号，各占 18..54 / 58..94（卡高 112），都碰不到卡边。
- 自检：`tests/suites/dimension_flow_test.gd` 新增 7 项（7 张卡、两张 Label、各自水平居中 ≤1px、都在卡内、
  卡底必须是 `panel_small` 而不是 `buttons/`）。

### 验证

- 全量：`_skeleton` 48 / `_shark` 43 / `_swamp` 46 / `_dim` **24**（+7）/ `_shop` 20 /
  `_melee` 14 / `_prog` 4 / `_temple` 12 / `_debug` 21 / `_bullet` 5 / 怪物契约 `_monstertest` **298**，
  全 0 FAIL；`_forestshot` **22**（+6）0 FAIL。
- `_dim` / `_shop` 的 `SCRIPT ERROR: save_png on null` 仍是 headless 预期，不是逻辑失败。
- 场景冒烟：维度界面 / 主菜单 / 新森林 / 维度关卡 / 圣殿 / 落叶镇，0 SCRIPT ERROR。
- 截图：`docs/ui_screens/02_dimension_menu.png`、`08_map_edge.png`（小地图整块都是地图了）。

### 还看得见、但这轮没动的

- **小地图上的树/怪很小**：顶视正交下 3~6px 一个，颜色和地面接近，只能看出地形和几个点。
  要可读得**另画标记点**（树/怪/门各自的小图标，不进 3D 渲染），那是新功能，不是修 bug。
- `tools/_mapedge.tscn` 是拍小地图截图的工具（森林）；维度关卡的小地图要看得临时
  进维度关卡截图（这轮的临时工具用完删了）。
- 仍未做的维度主角：**火山·火焰人 / 冰川·冰人**（步骤见 2026-10-11 那节）。

---

## 2026-11-25 怪刷进河里（用户截图报的）

- 现象：森林（`forest_level.tscn`）里偶尔有怪站在河道水面上不动。
- 真因：`_spawn_one()` 直接在整张图上撒点
  `Vector3(randf_range(-90,90), 0, randf_range(-40,40))` —— 河道是地图中间 x ∈ [-7.2, 10.2] 那一竖条，
  撒进去就等于刷在水里；而河道**是有挡墙的**（`_build_walkable_walls()` 按 `_kind_at()` 的 WATER 格子
  生成碰撞盒），所以怪一进去就被墙夹住，出不来。
- 修法（`forest_level.gd`）：
  - 新增 `_kind_at_world(pos)`：世界坐标 → 地形图像素 → 复用 `_kind_at()`；
  - 新增 `is_walkable(pos)`：**点本身 + 前后左右一个格子（CELL=2）都要不是水**。挡墙是按 2×2 格子
    生成的，只查点本身的话贴岸的点可能正好压在水格子的墙里；
  - 新增 `_pick_spawn_point()`：只取陆地、且离主角 ≥ `SPAWN_MIN_DISTANCE = 12` 米，
    抽 48 次仍不行就退回固定的 `SPAWN_SPOTS` 里离主角最远的那个；
  - `_spawn_one()` 改用它；开局那 10 只的固定点位抽成 `SPAWN_SPOTS` 常量（其中 (0,0,12)
    正好在第一座桥上，是陆地）。
- 兜底 `_rescue_stuck_enemies()`：每秒扫一遍 `Enemies`，谁站水里（只按点本身判，免得把
  贴岸的怪误捞）就把它丢回 `_pick_spawn_point()` 的落点 —— 存档 / 以后改刷怪逻辑 / 别的生成路径
  也不会留下清不掉的怪。
- 顺带：刷怪不再贴脸（原来随机点可能就在主角脚下）。
- 自检 `_forestshot` **+7 项**（现 28）：开局 10 点全在陆地、随机落点 200 次无落水、
  都离主角 ≥12m、真刷 40 只一只都没落水、森林有 Level 节点、手动丢进河里的那只确实在水里、
  跑 2 帧真 `_process` 后它被捞回岸上。
- 顶视整图抽查（60 只一起撒）：河道里 0 只，只有桥上站着怪。


---

## 2026-11-25 桥上穿模（脚下被切掉一截）

- 现象：站在木桥上，人物脚会被切掉一点点（截图里靴子整只没了）。
- 真因：河面和两座桥是**3D 薄板**（`_build_water_bridges()` 的 BoxMesh）：
  水面 y=0.00..0.04、桥面 y=0.02..0.10。人站在 y=0，桥面在脚上方整整 **0.10** ——
  从 45° 镜头看，桥面比脚"更靠近相机"，深度测试就把脚下那 0.10 盖掉了
  （≈ 人物高度的 5%，正好是整双靴子）。**不是动画/贴图问题，是几何高度问题。**
- 修法：**河面和桥面画到地面着色器上，删掉 3D 薄板**。
  - `assets/shaders/forest_ground.gdshader` 新增 `river_x / river_z / bridge_z / water_col / bridge_col`，
    在草地/土路混完之后按 uv 区间叠水色和桥木色（水面加一点点贴图起伏）。
  - `forest_level.gd`：`RIVER_*` 之外新增 `BRIDGE_Z = [12.27, 22.37]`、`BRIDGE_DEPTH = 7.9`，
    `_build_ground()` 里把世界坐标换算成 uv（`_bridge_uv_z()`）传给着色器；`_build_water_bridges()` 整个删掉。
  - ⚠️ 着色器的 **ALBEDO 是线性空间**，原来 3D 材质的 `albedo_color` 是 sRGB：直接把
    `Color(0.10,0.33,0.52)` 塞进 uniform，水面会白白亮一大截（实测 90,159,202 vs 旧的 38,88,140）。
    现在用 `Color(...).srgb_to_linear()` 转完再传，颜色和旧版一致（26,86,141 / 109,73,44）。
  - 现在走人的地面只有那张 y=0.01 的四边形，人脚不再可能被任何东西盖住。
- 自检 `_forestshot` **+2 项**（现 30）：森林里没有 3D 河/桥薄板（BoxMesh 计数 = 0）、
  地面着色器确实收到了 `river_x / bridge_z / water_col`。
- 视频/截图验证：站在桥中间拍图，靴子和影子都在；俯视整图河/桥位置与旧版一致（`docs/forest_map_ingame.png`）。
- 文档同步：`docs/关卡设计手册.md`（河道/木桥的实现）、`docs/森林环境美术标准.md`
  （补了"走人的平面上不要摆 y>0 薄板"的硬约束）。


---

## 2026-11-30 作业仓库（magic_game-homework-）

这份仓库是 **magic_game 的作业提交版**：游戏内容与主仓库一致（同一份工作树，去掉了本地工具、
构建产物和 `.venv-art`），另外按要求做了两件事 —— **加自动测试** 和 **整理仓库结构**。

### 测试：`tests/` 接管全部自检

- 原来散在 `tools/_*.tscn` 的自检场景全部搬进 `tests/suites/` 并改名成"能力名"：
  `_skeleton→skeleton_test`、`_shark→shark_test`、`_swamp→swamp_test`、`_dim→dimension_flow_test`、
  `_shop→shop_enchant_test`、`_melee→melee_combat_test`、`_monstertest→monster_contract_test`、
  `_bullet→projectile_test`、`_prog→progression_test`、`_temple→temple_level_test`、
  `_debug→debug_mode_test`、`_forestshot→forest_level_test`。
- 新增套件 **`input_map_test`（36 条）**：把 README 操作表和 `project.godot` 的 InputMap 钉成契约
  （动作存在、按键一致、无冲突、无僵尸动作）。
- **`tests/run.sh`** 是统一入口：自动发现 `tests/suites/*_test.tscn` 和 `tools/*_test.py`，
  逐个独立进程跑、汇总 `TEST PASS/FAIL`、对 `tests/baseline.tsv` 比对断言条数，给退出码。
  另有 `make test` / `make test-one SUITE=forest` / `make baseline`。
- **无头可跑**：新增 `tests/support/screenshot.gd`，无渲染上下文时截图直接跳过 —— 以前
  `save_png` 在 headless 下报错会**中断当前函数**，把后面的断言全跳过却仍然"看起来跑完了"。
- **测试不写仓库**：截图写 `user://`；要更新 `docs/` 里的图请跑 `make shots`（工具，不是测试）。
- **CI**：`ci/tests.yml`（Godot 4.7.2 无头 + 资源导入 + 全量测试 + 失败上传日志）。
  暂放 `ci/`：当前 token 没有 `workflow` scope，push 这类文件会被 GitHub 拒；
  搬到 `.github/workflows/` 就能启用（文件头写了命令）。
- 基线（本机 macOS headless）：**13 个 Godot 套件 + 1 个 Python 套件 = 629 条断言，0 FAIL**。

### 结构

- `tests/` 只放测试（suites / support / run.sh / baseline / README），`tools/` 只放工具
  （美术生成器、截图/预览、飞书同步），并新增 `tools/README.md` 登记每个脚本的用途；
  删掉孤儿脚本 `_frametest.gd`（只剩脚本没有场景）。
- README 拆成入口 + 设计/工程文档：`docs/设计说明.md`（数值/技能/怪物）、
  `docs/技术约定.md`（2.5D 场景与美术约定）、`docs/路线图.md`；新增 `docs/README.md` 文档导航。
- 新增 `Makefile`（run / import / test / baseline / shots）、`CONTRIBUTING.md`、`.gitignore` 补齐。

---

## 2026-11-30 出战信息搬到角色头顶

- 用户要求：把左下角那两行字（「出战：炎之微精灵 Lv.1」「燃火弹 · 温度耐受+6 湿度耐受−5」）
  **除了操作提示**，都放到角色头顶，并优化排版。
- 新增 `scripts/ui/player_nameplate.gd`，挂在 `scenes/player/player.tscn` 的 `Nameplate` 节点上
  （y=2.15，在 2.0 高的精灵头顶之上）：
  - 两行各自一个 `Label3D`：第一行「加护名　Lv.N」（字号 72，用元素色提亮 34%），
    第二行「法术　·　耐受加成」（字号 44，米白）；都 billboard + `no_depth_test`（树挡不住），
    深色描边保证在土路/草地都能读，pixel_size 0.0055。
  - 数据只读单例：`Mage` + `GameState.level` + `MageData.summary()`；接
    `Mage.active_changed / acquired_changed / loadout_changed` 和 `EventBus.player_leveled_up`。
  - 「加护 N」只在**已有额外元素**（N>1）时显示，开局不占地方。
- `hud.gd` 删掉 `_mage_line`（字段 / 创建 / `_refresh_mage_line` / 三处空壳信号处理），
  左下角只留**状态行 + 操作提示**（`K 普攻 · J 元素` 这类要边看边按的信息）。
- `MageData.summary()` 数字前补空格：「温度耐受 +6」而不是「耐受+6」（负号用 −）。
- 自检：`forest_level_test` +7 条（信息牌存在 / 两行 / 第一行含加护名+Lv / 第二行含法术名 /
  在头顶 y>1.5 / 换加护时跟着变 / 操作提示仍在 HUD），现 **37 条**；全量 656 条 0 FAIL。
- 文档：`docs/设计说明.md` 的 HUD 布局改成当前版（并修掉旧的 X/C/V 键位表 → N/M/I）；
  `docs/UI美术标准.md` 坐标表补「头顶信息牌」、删掉旧的「法师/状态行 430×52」；
  `docs/森林新版.png` 换成本轮截图。

---

## 2026-12-02 森林改为随机生成（路 + 林带 + 空气墙）

用户给了草图：黑框只是生成范围，真正的地图是**沿黄线长出来的异形林地**；
蓝点出生、黑点终点，两点在框的两侧；地图做大、边缘加空气墙，走到墙边不要看到地图边缘。
反馈一轮之后定稿：**路要宽 3~5 倍**、**森林的走势要跟路一样**（不是圆）、**路必须曲折**。

- 新增 `scripts/world/forest_map.gd`（纯数据生成器，给定种子结果完全一样）：
  - **先定路线**：三层正弦叠加（1.4 / 2.8 / 5.2 个周期），横向振幅约 ±0.13 个地图高 →
    反复摆动、x 单调；采样成折线给遮罩/殿堂用。
  - **林带沿路线长**：按"到中心线的垂直距离"判格子——路面（22 米宽）内是 PATH，
    路面到 `band_half`（路 + 13~30 米，沿路随机起伏）是 FOREST，再外面是 OUTSIDE；两端收口。
  - 河：中段竖向切一刀（宽 14~20 米），桥架在路线过河点的 z，桥面 18 米深。
  - 出生点/终点：框的左右两端，`route_z()` 定高度；殿堂贴路两侧、护法者在终点前、宝箱在林带边缘。
  - 树：林带内 3 格一株、越靠边缘越密；林带外再补一圈树墙。
  - 遮罩：**逐列**画（列内上下边界跟路线走），0.5 米一个像素，所以边缘平滑；颜色即地形
    （绿=林地、白=路、蓝=河、品红=桥、黑=区域外）。
- `scenes/forest/forest_level.tscn` / `scripts/world/forest_level.gd`：
  - 理论框 288×168（旧版 200×96），地面四边形再外扩 48 米；旧的手摆美术（ForestArt / 旧水面）全部藏掉。
  - 空气墙改成沿林带边界一格一格铺（水也是墙，桥除外）；小地图边界 = 林带包围盒。
  - 刷怪/救人全部改问生成器（`is_walkable` / `is_passable`），水/区域外不刷。
- `assets/shaders/forest_ground.gdshader`：改成按遮罩颜色分辨地形（桥必须先判，品红也满足"蓝>绿"），
  区域外压暗成"密林下"，`filter_linear` 让路缘 1~2 像素羽化。
- `GameState.map_seed`：新开一局摇一个、存进存档；读档/死亡重开用同一个种子 → 同一张地图。
- 自检：新增 `tests/suites/mapgen_test`（24 条：同种子同图、换种子换图、两点分居两侧、路线单调且曲折、
  路宽 ≥ 0.8×22 米、林地跟着路走、河/桥位置、刷怪安全性、殿堂/祭坛/宝箱/树的位置、地图变大）；
  `forest_level_test` 更新到 40 条（开局怪站位、遮罩、小地图边界、无 3D 薄板、捞人）。
- 文档：`关卡设计手册` §0、`森林环境美术标准` §1.3 改成"随机生成"的规则；
  截图 `docs/forest_map_ingame.png`、`docs/森林新版.png` 重拍。

---

## 2026-12-02 审修复盘（按外部代码审查报告改）

用户给了一份外部审查（`docs/代码审查报告-2026-12-02.md`），让我分「真 bug / 故意设计」。
处理结论写在报告末尾的「九、修复台账」，这里只记要点：

- **S1-S8、S10 全修**（战斗死亡三连、处决取消钩子、领域限时减速、CLEARED 读档补门、
  维度主角读档错位、读档安全区、圣殿减伤双算、HUD 重建泄漏）。
- **S9 是误判**：森林场景根节点 `Main` 挂的就是 `world.gd`，`Survival.active` / `reset_*` / F5 都正常。
- **M 组修了 15 条**：M1/M3/M4/M5（原子写）/M6/M7/M8/M9/M10/M12/M16/M17/M18/M21/M23/M24/M29。
- **不改**：M13（手动普攻语义）、M15（幻影本来就该半透明）、单槽位/无对象池等设计取舍。
- **暂缓**：M2（vitality 接上=改数值平衡）、M11（竞技场已退役）、M14/M19（性能）、
  M20（圣殿存档）、M22（缺美术边框）、M25/M26/M27/M28（工具分类/本地脚本/场景 uid）。

工程侧：新增 `tests/suites/combat_regression_test`（15 条，真关卡真帧）；`save_system_test` 26 条、
`dimension_flow_test` 25 条、`mapgen_test` 24 条；全量 **704 条 / 16 个 Godot 套件 + 1 个 Python 套件**。
`make check` 全绿（含术语/文档引用/风格/脚本编译）。

---

## 2026-12-05 护法祭坛：活神像守关 + 圣殿门前两个选项

用户要求：沿途设护法的祭坛；进入范围后已刷的怪自动退到视线外消失、护法现身；打完才放行；
三位护法全打完本关结束；圣殿门前交互给两个选项（进圣殿 / 回选关界面并标记森林已通关）；
护法要是"活的神像"，并且**出一版完整美术设计（形象 + 攻击特效）**。

**美术**（`docs/护法美术标准.md` + `tools/gen_guardian.py`）：
- 形象：一块风化的深灰蓝石碑，方正面具 + 两道竖眼缝（元素色）、胸口菱形符文核心、
  两只悬空石拳（比头大）、脑后残缺石环、没有腿（石裙悬浮）。"活"在：眼缝会眨、符文呼吸、石屑掉落。
- 112×112 / 12 FPS / 脚底锚点 96 行；idle 4、move 6、attack 6、special_slam 6、special 6、hurt 2、death 6、spawn 4（40 张帧）。
- 三招分镜（含特效）：① 掌击（两段扇形 + 弧光）② 砸地（预警圈 0.75s → 冲击波环 6 帧）③ 符文射线（法阵 4 帧蓄力 → 贴地锥形光束）。
  阶段二（HP<50%）：裂纹变亮、出手 -30%、射线两连发。
- 特效资源 `assets/sprites/fx/guardian/`（14 张）；运行时由 `scripts/fx/guardian_fx.gd` 拼节点，全部贴地 y≤0.1、用完自毁。
- 帧契约已加进 `monster_contract_test`（guardian 一行，112×112）。

**玩法**：
- `scripts/enemies/guardian_idol.gd`（+ `scenes/enemies/guardian.tscn`）：extends EnemyBase，
  重写 `_update_movement` 跑三招状态机，关掉接触伤害；死亡留碎石堆贴花；挂 boss 组（HUD 血条）。
- `scripts/world/guardian_shrine.gd`：进入范围（layer 2）→ 升符文屏障（横跨林带）→ 召唤护法 → 监听死亡；
  屏障是 StaticBody3D，平时不挡人不可见。
- `forest_map.gd` 的 `guardians` 改成**路中间**三处（34%/60%/82%），屏障才拦得住；
  `forest_level.gd` 加护法进度、护法战期间停刷怪、三道全清 `_gate.unlock()`、`current_guardian()` 给 HUD。
- `temple_gate.gd`：没清完时提示还差几位；解锁后交互弹两个选项
  （`DialogueBox.show_choices` 新能力，数字键/鼠标点选）。
- 选"还有些东西没看到"→ `TempleProgress.mark_cleared("forest")` + 回选关界面；
  选关界面给已通关的维度挂"已通关"徽记（`dimension_menu.gd`）。
- HUD：森林里护法战时顶上显示"护法 · 石卫·燧" + 血条。

**自检**：`tests/suites/guardian_arena_test`（31 条：三座祭坛位置/名字/元素、进入范围退怪 + 屏障 + 现身、
护法战不刷怪、三招有特效且掉血、阶段二、打倒放行、三道全清开门、门前两个选项、选项二标记已通关）。
`mapgen_test` 25 条、`monster_contract_test` 365 条；全量 **803 条 / 17 个 Godot 套件**，`make check` 全绿。

**已知限制**：森林关卡还没有 to_dict/from_dict，护法进度不进存档——中途 F5 再读档会回到"三位护法都站着"；
地图种子会保留（同一张图）。

### 2026-12-05 修：左下角微精灵头像被"盖住"

用户报左下角显示微精灵图标的地方被什么东西盖住了。查下来不是遮挡：
`c263771`（出战信息搬到头顶）删 `_on_loadout_changed` 时，把
`_portrait.texture = .../portrait_<属性>.png` 那句一起删了，之后没人再给头像赋贴图 ——
只剩头像框 + 经验环的深色轨道 + 血条，看起来就像被一块暗色圆盘盖住。

- `hud.gd` 新增 `_refresh_portrait()`：按当前出战微精灵的法术属性取
  `portrait_fire/ice/wind/arcane.png`；建头像时刷一次，`Mage.loadout_changed` /
  `active_changed` 时跟着换。
- `forest_level_test` +2 条（头像有贴图、贴图尺寸正常）。

### 2026-12-05 实装护法外部美术（guardian_assets_v1）

用户给了 `guardian_assets_v1.zip`（112×112×40 帧 × 火/霜/风 三套 + 特效三套），替换掉之前脚本生成的那版：

- 资源：`assets/sprites/monsters/guardian/{,frost/,wind/}`、`assets/sprites/fx/guardian/{,frost/,wind/}`；
  `tools/gen_guardian.py` 删除（避免再跑一次把交付图覆盖掉）。
- 代码：`EnemyBase` 新增 `sprite_variant` + `tint_sprite`；`GuardianIdol` 按元素设变体、
  关掉元素染色（交付立绘自带配色）；`GuardianFx` 全部接受 `variant`，缺图回落根目录。
- 表现修正：冲击波/预警圈/碎石堆改成**平铺**（交付的环是地面环，billboard 立起来只剩半圈）；
  护法阴影 3.6 → 3.0m；HUD 的护法 toast 从"战斗后续接入"改成"护法现身：XXX"。
- 自检：`guardian_arena_test` 31 → 39 条（三套立绘目录、霜/风特效齐全）；
  `monster_contract_test` 365 条照旧全过（帧数/尺寸没变）。

### 2026-12-05 修：护法脚下"半张另一帧的贴图"

用户报护法下面还有半截别的贴图。查下来是**交付帧的切片溢出**：112×112 的帧按网格从拼版切，
很多帧最底下一行带着下面那一格雕像的头顶/光环（y≥109、x 51~70）。

- 新增 `tools/fix_guardian_bleed.py`：最大连通域当身体，其余**离上/下边不足 2 行**的连通域清透明；
  三套变体一起跑、幂等，共清约 11.6 万像素（第一版只清了下面，受击帧上面还留着上一格的裙摆）。
- 帧尺寸/帧数没变，`monster_contract_test` 365 条照旧；`docs/护法美术标准.md` §8.2 记了这条，
  并给美术留了反馈（导出留 2~3 行安全边）。

### 2026-12-05 护法美术 v2（修"不该出现的分割"）

美术重新交付 `guardian_assets_v1 (1).zip`：去掉邻格溢出、立绘裁紧到 112×112（雕像基本占满画布）。

- 资源整体覆盖（120 帧 + 三套特效），`tools/fix_guardian_bleed.py` 删除（v2 不需要清洗）。
- 立绘裁紧后同样 `pixel_size` 会显得更大：护法场景保持 0.024，实际约 2.6m 高、脚底贴地。
- 帧数/尺寸/目录结构不变，`monster_contract_test` 365 条、`guardian_arena_test` 39 条照旧全过。

### 2026-12-05 护法美术 v2 收尾：death 帧导出错行

v2 的 `death_02..05` 是站立姿势（对照全动作表确认，火/霜/风三套都一样），死亡动画会先塌成碎石再站起来。
处理：`GuardianIdol._ready()` 里裁掉 death 的第 3 帧以后（只留闪白 → 碎石两帧），
`monster_contract_test` 的 guardian 契约改成 `death: 2`；已写进美术标准 §8.2 作为待补项
（美术补正确的碎石沉降帧后，把裁剪去掉、契约改回 6）。

---

## 2026-12-06 四处魔法殿堂 + 四位护法 + docs 分类

读飞书知识库（研发部门 / 关卡设计 / 背景故事 三个空间）后，按原文《森林.docx》把森林对齐了设计：

**docs 分类**（每个品类一个文件夹）：
```
docs/design/   策划：游戏说明、关卡设计手册、机制、路线图、立项/需求/可行性、reppit 调研
docs/art/      美术标准：角色、怪物、森林环境、UI、AI 生图、全身帧流程
  art/guardians/  护法总则 + 树木 / 高阶魔法 / 灵魂 / 不死（四份）
  art/halls/      魔法殿堂美术标准（树 / 河 / 动物 / 秘法 四座）
docs/tech/     技术约定、开发指南、调试、adr、demo、skills
docs/process/  打包、飞书同步
docs/history/  旧版美术标准、退役 3D 方案、实验报告
docs/reviews/  代码审查、怪物/UI 评审
docs/screenshots/  所有截图（make shots 写这里）
```
链接全部重算过；`tools/check_docs.py` 的索引规则放宽到"文件夹被列出即可"；AGENTS/README/CONTRIBUTING/GLOSSARY 同步。
飞书同步工具（`tools/feishu_docs.py`）的默认清单换成新路径，并加上护法四份 + 殿堂那份。

**玩法**：
- `ForestPowers` 单例（树/河/动物/秘法），四处殿堂 `interact()` 各给一种；圣殿门 = 四力集齐 + 四护法全倒。
- 四位护法各自独立的"可击杀条件"：
  - 树木护法：每 5s 偷一张法术（`SpellBook.silence_random`），第 3 次枯死 8s（伤害 ×2.5）；
  - 高阶魔法护法：非空档免疫，每次大招收招后 5s 法力空档（×2.5）；
  - 灵魂护法：默认隐身不可打，森林主角 **Q 净化咒** 照出 6s（×1.5）；
  - 不死护法：血空即再生，必须引到"飞升者住所"结界圈里和玩家一起待着 → 闭门才真死。
- 森林 Q = 净化咒（清负面 + 解除法术沉默 + 照亮灵魂护法），20s 冷却。
- 生成器：四处护法祭坛（26%/46%/66%/86%）；殿堂仍是四处（18/38/58/78%）。
- 美术：四护法/四殿堂的**标准已出**，实机暂用石卫立绘占位（元素色区分），等美术按标准交付。

**自检**：`guardian_arena_test` 重写为四殿堂 + 四护法（30 条）；`mapgen_test` 四祭坛；全量 **800 条 / 17 套件**；`make check` 全绿。

### 2026-12-07 四位护法美术实装（guardians4_assets_v1）

交付包 = 四套 112×112×40 帧 + 四套专属特效（tree/archmage/soul/undying），和四份美术标准的资源清单一一对应。

- 资源：`assets/sprites/monsters/guardian_{tree,archmage,soul,undying}/`、`assets/sprites/fx/guardian/{tree,archmage,soul,undying}/`。
- 场景：四个护法场景的 `monster_id` 改成各自的立绘目录；`GuardianIdol` 只对旧"石卫"套用 frost/wind 变体与 death 裁剪。
- 特效：`GuardianFx.themed()` 新接口，按 `fx_theme` 播专属特效 —— 树木（steal_beam / wither_leaves）、
  高阶魔法（mana_gap_ring）、灵魂（purify_burst）、不死（regrow / seal_ring / door_close）。
- 契约：`monster_contract_test` 加四行（112×112、8 个动作），全量 629 条。

### 2026-12-07 修：圣殿门交互崩溃（加固 + 测试）

用户报"打完之后与圣殿门交互会崩溃"。本地在 headless/窗口两种模式下都没能复现崩溃，
但顺藤摸到三处真实隐患并修掉：

- `GuardianFx` 里 `SpriteFrames.new()` 在 Godot 4.7 自带 `default` 动画，`add_animation("default")`
  会刷 `ERROR: SpriteFrames already has animation 'default'`（冲击波/法阵/主题特效每次触发都刷）；
  改成先 `has_animation` 判断。
- 门选项回调从匿名 lambda 改成命名方法 `_on_choice()`，并用 `call_deferred` 切场景 ——
  不在被释放的按钮 `pressed` 信号里直接换场景（这是最常见的"对象已释放"崩溃）。
- `DialogueBox._pick()` 加连点保护：数字键 + 鼠标同时触发只认第一次（否则会切两次场景）。
- 顺手修了刷怪兜底：某些随机种子下 64 次采样失败会落到"出生点 +6m"，10 只怪全刷脸上；
  现在兜底按 12/16/20/26/32m 绕圈找，且必须离玩家 ≥ 12m。

新增 `tests/suites/temple_gate_choice_test`（9 条）：用 holder 当 current_scene，
真跑两遍"集力+清护法 → 按 F → 选①进圣殿 / 选②回选关界面并标记森林已通关"。
全量 1077 条 / 18 个 Godot 套件，`make check` 全绿。

### 2026-12-07 圣殿门崩溃的真正原因：DialogueSystem.say 不存在

用户复现报错：`Invalid call. Nonexistent function 'say' in base 'Node' (dialogue_system.gd)`。
`temple_gate.interact()` 在"门还锁着"的分支里调了 `DialogueSystem.say(...)`，但这个单例只有
`start(dialogue_id)`（台词都在 json 里），根本没有 `say` → 一按 F 就抛错。

- 给 `DialogueSystem` 补了 `say(speaker, text)`：临时一句话，走 `line_shown` → `advance()` → `dialogue_finished`，
  不用建 json（这类系统提示不该占台词表）。
- `temple_gate_choice_test` 加 4 条：刚进关卡门锁着 → 提示还差什么 → 按 F 弹提示不崩 → 提示能关掉。
- 顺手用脚本扫了一遍所有单例的方法调用，确认没有第二个"调不存在的方法"。

### 2026-12-07 补：护法祭坛"开局误触"（森林测试偶发 0 只怪）

调试中发现另一个偶发问题：关卡 `_ready` 期间玩家可能还在默认位置，祭坛 Area3D 会把它当成
"踩进范围"，于是开局就把 10 只怪全 retreat 掉（测试里表现为"开局就撒了一批怪 实际 0 只"）。

- 祭坛 `_ready` 先 `monitoring = false`，等 0.6s（玩家摆到出生点后）再开；
- `_on_body_entered` 加距离校验：只在玩家距离祭坛 ≤ trigger_radius × 1.6 时才认。

### 2026-12-07 补回元素微精灵祭坛

用户报"获得微精灵加护的交互物不见了"。根因：7b5e89d 把"元素殿堂"改造成"魔法殿堂（自然力量）"时，
`Mage.acquire()` 那条线被整段换掉，森林里就没有再加元素加护的地方了。

- 新增 `scripts/world/spirit_shrine.gd`（元素微精灵祭坛，原 element hall 的实现），
  `forest_map.gd` 的 `spirits` 四处（10/30/50/70%，路侧 ±4.5m），`forest_level._build_spirits()` 造出来。
- 两套交互物分工写进 `docs/design/关卡设计手册.md` 与 `docs/art/森林环境美术标准.md`：
  殿堂 = 自然力量（ForestPowers），祭坛 = 元素加护（Mage.acquire）。
- `guardian_arena_test` +6 条：四处祭坛、元素顺序、初始微精灵显示"已获得"、交互 1 号祭坛真的多一个加护、重复交互不加。

### 2026-12-07 殿堂 / 祭坛美术实装（含交互演出）

- 新生成器 `tools/gen_halls_shrines.py`（Pillow）：4 张祭坛立绘 96×128、4 套殿堂墙/顶/顶饰贴图、
  两套 6 帧演出（`fx/shrine/bless_*`、`fx/hall/power_<theme>_*`），共 64 个文件。
- `spirit_shrine.gd`：改用立绘（元素色晶体），获得加护时播 `BlessingFx.shrine_bless()`（祭坛 + 玩家各一次）。
- `micro_spirit_hall.gd`：改成 3D 低模 + 像素贴图（墙/顶/门/顶饰/内部光），获得力量时播 `BlessingFx.hall_power()`。
- 新 `scripts/fx/blessing_fx.gd`：6 帧演出播放器（billboard，播完自毁，组 `blessing_fx` 供测试断言）。
- 文档：`docs/art/halls/` 补实装与演出分镜（§9/§10）；新增 `docs/art/shrines/元素微精灵祭坛美术标准.md`（含演出分镜）。
- 测试：guardian_arena_test +6 条（殿堂贴图/顶饰/力量演出、祭坛立绘/加护演出）。

### 2026-12-07 殿堂再出一版 2D（可切换）

用户要求"再做一版 2D 的试试"。殿堂现在两种美术风格共存：

- `hall_<theme>_2d.png` 256×256 整张像素立绘（台基/砖墙/拱门/两窗/两层屋顶/顶饰），
  `micro_spirit_hall.gd` 新增 `@export var style := "2d"`，`"3d"` 保留原来的低模+贴图搭法。
- 两版交互、演出（`BlessingFx.hall_power`）完全一致；`_refresh` 对 2D 用整体提亮、对 3D 用门/墙/灯。
- 测试改成"2D 立绘或 3D 贴图都算有美术"，`guardian_arena_test` 42 条仍全过。
- 文档：殿堂标准新增 §11（两版对比、结构图、切换方式）。

### 2026-12-07 殿堂定稿 2D：删掉 3D 那版

用户对比后选 2D（"我更喜欢 2d，3d 的标准删除吧"）。

- `micro_spirit_hall.gd` 只剩 2D 立绘路径：删掉 `style` 开关、3D 低模搭法（盒体/屋顶/门/顶饰/贴图材质），
  保留门口呼吸灯（OmniLight 1.1~1.7）与获得力量的演出。
- 删掉 3D 贴图资产（`hall_<theme>_wall/roof/ornament.png` 共 12 张），生成器只产 2D 立绘 + 24 张演出。
- `docs/art/halls/魔法殿堂美术标准.md` 重写成 2D 单版：规格/结构/配色/演出分镜/资源/接线，
  并在 §7 记下"殿堂允许整张立绘"的约定例外与理由。
- 2D 打磨：地面阴影 alpha 60→45、屋顶加檐口暗带、门灯呼吸。
- 测试改成"殿堂必须是 `_2d` 立绘"；全量 1096 条 0 FAIL。

### 2026-12-09 技能特效重构：属性命中粒子 + 团队技能演出

- 新 `tools/gen_skill_fx.py`：6 属性命中粒子（fire/ice/wind/water/dark/arcane × 6 帧 64×64）+
  3 个技能演出（heal/berserk/burst × 6 帧 96×96）。
- 新 `scripts/fx/hit_fx.gd`：`HitFx.spawn()` 在命中点播对应元素的粒子，组 `hit_fx`，播完自毁；
  接进 `magic_projectile._hit_body()`（弹体）和 `spell_book._area_damage()`（范围法术，每个被命中敌人一次）。
- 新 `scripts/fx/skill_fx.gd`：`SkillFx.spawn()` 播 heal/berserk/burst；
  `skills.activate()` 里牧师/战士激活时播 heal/berserk，勇者 `_cast_hero()` 播 burst（与 SkillRing 分工：圈给人看范围，演出给人看状态）。
- 新 `docs/art/fx/技能特效美术规范.md`：帧契约、六属性配色/粒子形状表、三技能分镜、资源清单、接线、禁止事项。
- 新 `tests/suites/skill_fx_test`（19 条）：四属性弹命中生成对应粒子、三技能激活生成对应演出。
- 全量 1115 条 / 19 Godot + 2 Python 套件 0 FAIL。

### 2026-12-09 修：殿堂/祭坛/宝箱泡进河里

用户截图：动物之殿堂一半泡在河里。根因：`_place_landmarks()` 按固定偏移把殿堂摆在路侧，
没查那块地是不是陆地（河道正好横切时就会中招）。

- 新增 `_roadside_spot(x, off, side, half_x, half_z)`：先按原侧原偏移，不行就缩偏移、换侧、
  沿路前后挪 6/12/20/32m，全都不行才退回主路（主路一定是陆地）；用 `_fits()` 检查
  中心 + 四角 + 边中点共 9 个点是否 `is_walkable()`。
- 殿堂（9×7）、元素祭坛（3.6m）、隐藏宝箱都改走这个函数。
- `mapgen_test` 加 1 条：连续 12 个种子生成的殿堂/祭坛/宝箱，占地全在陆地上。

### 2026-12-09 实装技能特效资产包 v1

- 美术交付 `skillfx_assets_v1.zip`（54 帧）与《技能特效美术规范》完全一致，直接覆盖
  `assets/sprites/fx/hits/`（6 元素 × 6 帧 64×64）与 `assets/sprites/fx/skills/`（3 技能 × 6 帧 96×96），
  代码零改动；交付 README 留档到 `docs/art/fx/技能特效资产包-v1-说明.md`。
- `tools/gen_skill_fx.py` 降级为占位生成器（重跑会覆盖交付素材，交付后别跑）。
- 顺手修：`Arch.AURA` 的光环圈以前每帧 spawn 一个 SkillRing（一分钟几百个节点），
  改成每个光环 1.6 秒最多一个。

### 2026-12-09 技能特效换成资产包 v2

- v2 相对 v1：命中粒子**去掉扩散圆环**（只留闪光 + 粒子飞散），技能演出保留脚下环；
  判定理由：命中点大环容易和技能范围圈（SkillRing）混淆，视觉噪音大。
- 54 帧直接覆盖，代码零改动；交付 README 存档 `docs/art/fx/技能特效资产包-v2-说明.md`（v1 说明删除）。
- 规范 §2 的分镜表同步改成 v2（去掉环的描述），并记录了"为什么去掉环"。

### 2026-12-09 补：主角绝技（I）的特效与规范

用户问"i 技能是没给美术标准吗，怎么没有新特效"——确实漏了：之前只覆盖了属性攻击命中、
X/C/V 团队技能，**I（hero_skill）** 一直只有范围圈或干脆没有画面。

- 新增 4 套演出（96×96 × 6 帧）：`purify`（森林净化）、`decay`（骨头人骨化衰败）、
  `oxygenate`（鲨鱼人氧合）、`mud_feast`（泥人泥沼吞噬），生成器 `gen_skill_fx.py`。
- `SkillFx.IDS` 扩到 7 个；接进 `_purify()`、`cast_decay()`、`cast_oxygenate()`、`cast_mud_feast()`；
  范围圈（SkillRing / GuardianFx.shockwave）保留，两者分工不变。
- 规范新增 §8「主角绝技（I 键）」：四位主角的配色、分镜、接线、与范围圈的分工。
- `skill_fx_test` 扩到 24 条：四个 id 素材各 6 帧、森林按 I 净化真的播 purify。

### 2026-12-10 实装主角绝技特效增量包 v3

- 美术交付 `skillfx_v3_hero_incremental.zip`：purify / decay / oxygenate / mud_feast 各 6 帧（96×96），
  与规范 §8 逐项一致，直接覆盖之前的占位生成版，代码零改动。
- 交付说明存档 `docs/art/fx/技能特效资产包-v3-主角绝技-说明.md`；规范 §8 补实装记录。
- `gen_skill_fx.py` 里这四套仍是占位（重跑会覆盖交付素材）。

### 2026-12-20 接手：收尾背包与武器附魔界面重绘

上一任在 12-16~12-20 之间做了战斗手感（命中停顿/击退/经验球吸附/音效）、战斗 HUD 重绘、
森林地表更新，并留下了未提交的背包与附魔界面重绘。这次接手验证后收尾：

- `book_ui.gd` 重写 + 新增 `scripts/ui/bag_art.gd`（深蓝底/黄铜边/宝石的自绘装饰层；
  坐标按 1600×900 写死，与战斗 HUD 同配色）；B 开背包、R 切换出战位、Esc 逐层返回；
  武器附魔面板 1040 宽、按卷轴行数取高（596/718/840），3 个附魔槽；
- `tests/suites/shop_enchant_test.gd` 扩到 84 条：祝福、出战位与附魔槽装卸、满栏提示、
  悬停/焦点详情、全库存边界、逐层退出、施法与存档往返；
- README / 玩法教学 / 游戏说明 / UI 美术标准 §3.8/§3.9 / GLOSSARY 同步；重拍
  `docs/screenshots/bag_case.png`、`weapon_enchant.png`；
- 全量 1217 条 / 21 个 Godot 套件 + 2 个 Python 套件 0 FAIL；`make check` 全绿。

### 2026-12-20 沙漠维度：3 分钟 + 机器人精英 + 大 BOSS「铁骸巨像」

用户要求：沙漠的精英怪做成机器人（类似森林护法），地图用旧的，机制沿用原版，一局 3 分钟，
每 30 秒一只精英，最后来一个大 BOSS（不用熊）。

- 新关卡脚本 `scripts/world/desert_level.gd`（extends dimension_level，`scenes/world/desert_level.tscn` 复制旧场景）：
  180 秒；第 30/60/90/120/150 秒各一只精英（盾卫→重炮→割裂→爆裂→强化盾卫，power_scale 1.0→1.6）；
  3:00 小怪与未死精英退场，BOSS 登场；BOSS 死 → 清空 + 圣殿门 + 通关标记；存档多记 elite_index / elite_timer / boss_health。
- 四位机器人精英（各有杀法）：`robot_shield`（正面 25%，绕侧背；盾撞后硬直）、`robot_cannon`（平时 35%，蓄力 220%）、
  `robot_blade`（过热 240%）、`robot_bomb`（引信烧完前打掉就不炸）；大 BOSS `boss_robot`「铁骸巨像」
  （重踏 / 炮幕 / 冲锋，半血二阶段）。新基类 `robot_elite.gd`。
- 新美术：`tools/gen_desert_robots.py` 生成 4 精英 × 40 帧（112×112）+ BOSS × 40 帧（144×144）+ 炮弹 `robot_shell.png`；
  标准 `docs/art/robots/沙漠机器人美术标准.md`。
- HUD：沙漠有活着的精英时顶部显示「精英 · 名字」+ 血条，BOSS 阶段显示「BOSS · 铁骸巨像」+ 血条；
  `dimensions.gd` 的 `level_scene()` 把沙漠指向新关卡；维度菜单统一走 `level_scene()`；DebugMode 同步。
- 测试：新 `desert_test`（54 条：时长/精英节奏与顺序/强度/不贴脸/四种杀法倍率/自爆不炸/BOSS 流程/存档）+
  `monster_contract_test` 加 5 行（964 条）+ `dimension_flow_test` 沙漠场景断言改 DesertLevel。
- 全量 1606 条 / 22 Godot + 2 Python 套件 0 FAIL。

### 2026-12-21 沙漠打完 BOSS 后的圣殿门：和森林一样两个选项

- 根因：`temple_gate.gd` 只按森林的「四力 + 四护法」判门槛（`_powers_left()` 在没有
  `powers_left()` 的维度关卡上回退成 `4 - ForestPowers.count()`），沙漠的门虽然会被
  `desert_level` 刷出来，却一直显示"还差 4 种自然力量"、交互只弹封印提示。
- 修法：`temple_gate.gd` 加 `_is_sealed()`——只有森林（或没写来源的老调用方）走封印检查；
  其它维度（沙漠 / 海洋 / 污地 / 火山 / 冰川）的 `_ready` 直接 `unlocked = true`，
  `get_prompt()` 返回「进入圣殿」，`interact()` 走同一段两个选项：
  「让我来结束这一切吧」进圣殿；「或许我还有些重要的东西没有看到」回选关界面并标记该维度已通关。
- 测试：`desert_test` 加 5 条（门可用 / 提示 / 两个选项 / 选项文案与森林一致）；
  `temple_gate_choice_test` 加 2 个沙漠分支（选①进 temple、选②回 DimensionMenu 且沙漠已通关），
  场景断言改用 `scene_file_path`（同一场景第二次加载时节点名会被自动改名）。

### 2026-12-21 海洋关卡：横向三段赛道 + 克苏鲁大章鱼

用户要求：海洋地图改成横向、从左打到右，上中下三条赛道（海面/浅海/深海）；怪主要在海面与浅海，
主角可躲深海但移速慢；海面攻击低、水里攻击高；BOSS 是克苏鲁大章鱼。

- 新关卡 `scripts/world/ocean_level.gd` + `ocean_world.gd` + `scenes/world/ocean_level.tscn`
  （x ∈ [-80,80]、z ∈ [-18,18] 的横向场；摄像机 yaw 0，屏幕上是上/中/下三条横带）。
  三段推进（8 / 10 / 12 只，强度 1.0 / 1.2 / 1.4，怪只刷在海面/浅海），段间海流屏障只挡玩家；
  第三段清完 → BOSS「克苏鲁大章鱼」。存档：phase / section / boss_health。
- 赛道倍率走 `PlayerEffects.set_zone(攻击, 移速)`：海面 0.7/1.0、浅海 1.2/1.0、深海 1.2/0.55；
  近战/弹体/魔法书/勇者爆发/处决都吃倍率；普通怪被夹在浅海边界（z ≤ 5.4）不进深海。
- 新 BOSS `scripts/enemies/boss_octopus.gd` + `boss_octopus.tscn` + `octopus_ink.tscn`：
  触手砸击（预警圈 0.8s → 4.6m）、墨汁弹幕（0.7s 蓄力 → 扇形 6 发）、深渊漩涡（5.5m 吸人 1s → 22 伤害）；
  半血二阶段；蓄势可处决打断；死 → 清空 + 圣殿门（非森林门直接可用，两个选项）。
- 新美术 `tools/gen_ocean_assets.py`：克苏鲁大章鱼 176×176 × 40 帧、墨水弹 24×24、海水可平铺贴图 64×64；
  标准 `docs/art/ocean/海洋关卡美术标准.md`；`monster_contract_test` 加 boss_octopus 一行。
- 路由：`Dimensions.level_scene()` / DebugMode 把海洋指向 `ocean_level.tscn`；HUD 加海洋横幅
  （"海洋 · 第 n/3 段 · 赛道 · 剩 n 只"）。`shark_test` 的场景断言改成 ocean_level。
- 测试：新 `ocean_test`（59 条）；全量 1816 条 / 23 Godot + 2 Python 套件 0 FAIL。

### 2026-12-21 海洋重做：立体的海（侧视 3D，按世界 Y 分深度）

用户反馈第一版"三条 z 赛道"是平面的，要求：**立体的海，3D 的，上就是上、下就是下**。

- 世界改成**竖直海水剖面**：X 水平（左→右）、**Y 竖直深度**（上→下），所有角色 z=0。
  海面 y∈(-4,0]、浅海 y∈(-10,-4]、深海 y∈[-18,-10]（水面 y=0）；摄像机 pitch 0 / yaw 0 正侧视。
  背景 = `backdrop.png`（64×512 竖向渐变：亮→暗，按世界 y 映射）铺在 z=-8 的大 Quad 上；海底珊瑚剪影；
  场景里删掉了那块贴地 `Ground`；俯视小地图在海洋用 `show_minimap()=false` 藏掉。
- `PlayerEffects.swimming`（海洋关卡 `_ready` 设 true、`_exit_tree` 复位）：
  - `player.gd`：`_apply_swim` X/Y 平面无重力移动（W=+Y 上、S=-Y 下），闪避/处决/rig 动作同步改 XY；
  - `player_spell_caster.gd` / `spell_book.gd` / `skills.gd`：瞄准/扇形/近战/范围改 XY 平面（`_facing` 用速度 x/y）；
  - `enemy_base.gd`：关重力；`direction_to_player()` 游泳时把竖直分量编码进返回向量的 z，
    子类老的 `velocity.x/z` 两行代码不动，基类在 `_update_movement` 后 `velocity.y = velocity.z; velocity.z = 0` 映射回 y；
    后坐力 / 减速 / 撤退同样处理；`_move_or_idle` 按 XY 判断移动。
  - `enemy_projectile.gd` 按同一编码把 z→y；`xp_orb.gd` 在 XY 平面跟随；`skill_ring.gd` / `melee_sweep.gd` 游泳时改面向相机的广告牌；
    `hero_stats.gd` 的鲨鱼"在游动吗"把 velocity.y 也算上。
  - `boss_octopus.gd` 直接原生用 X/Y（方向、墨汁扇形绕 Z、触手/漩涡判定零 z）。
- `ocean_level.gd` 重写：按 y 分深度段（`band_at(y)`，`BAND_ATTACK=[0.7,1.2,1.2]`、`BAND_MOVE=[1.0,1.0,0.55]`）；
  玩家边界夹 x∈[-79,79]、y∈[-17.4,-0.4] + 未打开的海流屏障（x=-24/30，竖墙只挡玩家）；
  怪 y 夹在 [-9.4,-0.7]（不进深海、不浮出水面）；刷怪/三段推进/海流/BOSS/存档结构沿用；
  BOSS 生成在 (62,-5)，圣殿门在 (62,-1.5)。
- 测试 `ocean_test` 重写为 71 条：在原有基础上加"摄像机正侧视/没有贴地 Ground"、"W 上 S 下、z 恒 0"、
  "深海游速低于浅海"、"魔兽在水里沿 y 往上游着追人"、"普通怪被拦在浅海（y≥-9.4）"。全量 1828 条 / 23 Godot + 2 Python 套件 0 FAIL。
- 美术标准 `docs/art/ocean/海洋关卡美术标准.md` 按侧视版重写；截图 ocean_surface/shallow/deep/boss.png（旧 ocean_lanes.png 删）。

### 2026-12-22 圣殿换新：3D 中殿地图 + BOSS 六翼太阳审判者（简易机制）；海洋换新美术包

用户："新作了圣殿的地图和boss，实装那个3d地图，还有boss，先实装美术，然后先简易做一个boss机制，后续再做特化设计，做完之后推仓库，两个都推。"

**圣殿（temple）**
- 美术包 `build/Solar-Temple-Art.zip` 已解包进仓库：`assets/models/temple/SolarNave.glb`（+ 3 张自发光贴图
  `SolarNave_{sun_floor,column,rose_wall}.png`）、`assets/sprites/temple/*.png`、`assets/sprites/monsters/boss_bear/temple/`（40 帧）、
  `docs/screenshots/temple_{nave,plan}.png` + `temple_seraph.gif`；实机图 `docs/screenshots/temple_game_{a,b}.png`。
- 重写 `scenes/temple/temple.tscn`：`Main` 挂新 `scripts/world/temple_world.gd`（环境：深蓝底 + Filmic + 冷色环境光 0.75；
  维度主角时关 Survival）；`SolarNave` 实例（152 网格：36×36 太阳罗盘地面、14 根立柱、玫瑰窗后墙、祭坛台阶、7 束日光柱）；
  删掉草地 `Ground/Mesh` 与森林 `Props`；`Ground` 只留隐形碰撞盒；新增 `ArenaWalls` 四壁（x=±13.4、z=-13.1/13.4）；
  `CameraRig` 新参数 `pitch -56 / yaw 0 / distance 31 / follow_offset (0,0,-3)`（`camera_rig.gd` 新增导出 `follow_offset`，
  其它关卡默认 0）；玩家出生 (0,0,4)；`minimap_bounds()` = Rect2(-18,-18,36,36)。
- `temple_level.gd`：`BOSS_SCENE = boss_seraph.tscn`，`BOSS_SPAWN = (0,0,-3.5)`。
- 新 `scripts/enemies/boss_seraph.gd`（继承 `boss_bear.gd`，简易机制=砸地+咆哮+贴身，数值略大；`display_name="六翼太阳审判者"`，
  覆盖 `_enter` 保持白色 modulate）+ `scenes/enemies/boss_seraph.tscn`（`monster_id="boss_bear"`、`sprite_variant="temple"`、
  `tint_sprite=false`、`pixel_size 0.038`、`max_health 1500`、`element 6`、slam 5.0m/28、roar 8.0m/22+13 击退）。特化后续再做。
- 测试：`temple_level_test` 12→36 条（3D 地图/立柱/贴图/无旧摆件/机位/四壁/小地图/BOSS 变体帧表/血量 1500×1.48/
  出生点/蓄势与处决打断/砸地命中与范围外不中/咆哮伤害+击退）；`monster_contract_test` 加 `boss_seraph`。

**海洋（ocean art 实装）**
- `assets/sprites/ocean/backdrop.png` 换成 Ocean-Art 美术包的侧视海水全景（8:7、水线 43%、天空/云/岛/浪花/水下光柱）；
  映射不变（y∈[+24,-32]、横向 5.625 次平铺）。
- `assets/sprites/monsters/{slime,goblin,beast}/ocean/`（水母/珊瑚蟹/鮟鱇鱼，帧结构同本体）；
  `ocean_level.gd` 刷 `slime/goblin/beast` 时 `sprite_variant="ocean"`（acid_spitter 不变）。
- `assets/sprites/monsters/boss_octopus/` 40 帧换成 Ocean-Kraken-Art 新帧（三叉戟王冠/三眼/蝠翼/粉色吸盘），代码不变。
- `docs/screenshots/ocean_{surface,shallow,boss}.png` 重拍；新增 `ocean_art_preview.png`、`ocean_cast.gif`、`ocean_kraken.gif`；
  删 `ocean_deep.png`；`docs/art/ocean/海洋关卡美术标准.md` 按新美术重写。
- 测试：`ocean_test` +1（水母/珊瑚蟹/鮟鱇鱼都穿 ocean 变体）→ 72；`monster_contract_test` 加 3 个 ocean 变体（共 1245 条）。

**别的**
- `skeleton_test` 的"右移真的移动了"在无头全量跑里会因 `_process` 比物理快而偶发 0.00m：改成按物理帧计数（攒 3 个物理帧再量），
  不再依赖 6 个 process 帧。
- 全量 2067 条 / 23 Godot + 2 Python 套件 0 FAIL。

### 2026-12-23 鲨鱼娘含氧规则：游动补氧封顶 65；越靠海面越高才吃气泡病；深海不会过高

- `hero_stats.gd` `_tick_shark`：游动 + 冷水产生的**正增量最多补到 OXY_SAFE_HIGH=65**（安全上限 50+band 15）；
  海面补氧按离海平面远近线性给：`OXY_SURFACE_GAIN=2.5/秒 × clamp((y+10)/9.6, 0, 1)`（y=-0.4 为 1，y=-10 为 0），
  只有这层能把氧顶过 65 → 气泡病；**深海（y ≤ -10）**：海面补氧为 0，超过 65 的氧以 `OXY_DEEP_RELIEF=6/秒` 压回 65，
  且深海不算气泡病（`_high_oxygen_severity()` 在深海返回 0，掉血与状态文字都不触发）。
  只在 `PlayerEffects.swimming`（海洋关卡）时按玩家 y 计算；陆上/圣殿 `_sea_position()` 返回 (0,0)。
- 测试 `shark_test` 42→52 条、`ocean_test` 72→74 条（真实海洋关卡里浅海/深海的海面补氧系数与深海判定）：游动补氧封顶 65 不报气泡病；靠海面 y=-1.5 比 y=-8 掉得慢；海面游动可顶过 65 → 气泡病掉血；
  深海 90 氧 1 秒不掉血不报气泡病、5 秒压回 65 以下且全程不掉血；深海游动封顶 65。
- 文档同步：关卡设计手册 2.3 / 6.2 / 速查、游戏说明 12.1/12.2、玩法教学海洋段、精灵与骷髅人机制、tests/README。

### 2026-12-23 圣殿解锁：通关任意一维就能进圣殿；海洋终点圣殿门两选项回归

- `TempleProgress.temple_unlocked()` = `cleared_count() >= 1`；`Dimensions.is_locked("temple")` 用它；
  `Dimensions.select("temple")` 解锁后可选；`Dimensions.level_scene()` 对 temple 返回 `res://scenes/temple/temple.tscn`。
- `dimension_menu.gd`：卡片锁定状态改走 `Dimensions.is_locked(id)`；没通关时圣殿副文案「通关任一维度后开放」；
  解锁后卡片可点 → `_enter_temple()`：来源 = `TempleProgress.cleared_ids()` 排最后的那位（只有一个就是它），
  用它的主角/技能（森林 → 普通法师 loadout 0），设 `TempleProgress.source_dimension` 后进 `temple.tscn`。
- 海洋终点圣殿门：核对已具备（ocean_level `_on_boss_defeated()` → 在 (62,-1.5) 生成同一份 `temple_gate.gd`，
  提示「进入圣殿」、两个选项；浮到海面 x≈62 按 F）。补 `temple_gate_choice_test` 海洋两分支：
  选①进圣殿（来源=海洋、主角鲨鱼娘）/ 选②回选关界面并把海洋标记已通关。
- 测试：temple_level_test 36→40（0 关锁着 / 清 1 关解锁 / 可选）；temple_gate_choice_test 21→30（海洋两分支）；
  dimension_flow_test 25→31（通关沙漠后圣殿卡可点 → 进 temple.tscn、主角骷髅人、来源 desert）；
  skeleton_test 的朝向翻转检查在物理帧回调里强制 skeleton 素材（修调度慢于固定帧号时偶发 flip 失败）。
- 全量 2116 条 / 23 Godot + 2 Python 套件 0 FAIL。

### 2026-12-23 终点传送门新美术：五个非森林维度换新立绘，森林沿用原版

- 美术包 `build/Temple-Gates-Art.zip` 解包：`assets/sprites/temple/gates/{desert,ocean,swamp,volcano,glacier}.png`
  （144×192 RGBA：埃及塔门 / 贝壳珊瑚章鱼拱 / 树根蘑菇拱 / 玄武岩熔岩拱 / 冰晶极光拱，拱顶都有八芒金太阳徽记）+
  `docs/screenshots/temple_gates.png`（横排预览）；实机图 `docs/screenshots/ocean_gate.png`。
- `scripts/world/temple_gate.gd`：`_build_art()` —— 非森林（`_is_sealed() == false`）且 `gates/<source_dimension>.png` 存在 →
  建 `Sprite3D` 节点 **`PortalArt`**（billboard Enabled、alpha_cut Discard、NEAREST、无阴影、统一 3.4m 高：
  `pixel_size = 3.4 / 贴图高`、`offset = (0, 贴图高/2)` 底边落在门节点原点）；森林 / 没写来源的老调用方 → 原版
  `_build_original_art()` 黄色发光门框（节点名 `GateMesh`，外观与之前一致）。碰撞盒 / 提示文字 / 两个选项 / 生成位置全不变。
- 测试 `temple_gate_choice_test` 30→48 条：`_case_gate_art()` 逐维度核对五个 id 的贴图路径、广告牌 / alpha 裁剪 /
  脚底对齐 / 3.4m 高，确认仍直接可用；森林与无来源调用方仍是原版 GateMesh、没有 PortalArt。
- 文档：`docs/art/temple/圣殿美术标准.md` 新增 §5 终点传送门；docs/README、关卡设计手册 §7.7、tests/README 同步。
- 全量 2116 条 / 23 Godot + 2 Python 套件 0 FAIL。

### 2026-12-23 鲨鱼娘改手动攻击 + E 技能改到 O + 鲨鱼/骷髅人 O 大招

- 键位：`project.godot` 的 `skill_mage`（原 E，魔法书/魔法师）physical_keycode 69→79（O）；`input_map_test` EXPECTED 改 KEY_O；
  HUD `SKILL_KEYS` 改 `["N","M","I","O"]`；`skills.gd` `_add(MAGE, "skill_mage", "O")`。森林操作不变（第四格 J 元素）。
- O 槽分流：`Skills.activate(MAGE)` → `HeroStats.has_ultimate()`（鲨鱼娘 / 骷髅人）走 `HeroStats.cast_ultimate()`，
  其余角色仍 `SpellBook.cast_active()`（放出战格里的魔法书 / 卷轴，原 E 技能）。
  HUD 第 4 格对这俩主角显示大招图标 `assets/ui/astrolabe/skill_o_<hero>.png` + O 键标签 + `ultimate_cooldown_left()`；
  状态栏加 "O 名称：就绪/xx s"，鲨鱼另显示 "J 潮涌弹（手动）"。
- 大招（都在 `scripts/core/hero_stats.gd`；新常量 `ULT_COOLDOWN 20s`、`ULT_MANA 15`，伤害吃 `PlayerEffects.damage_scale()` 与属性相克，
  `_ult_aoe()` 按 `PlayerEffects.swimming` 选 X/Y 或 X/Z 平面；`_ult_cd` 独立于 Q 的 `_decay_cd`，`setup()` 里清零）：
  - 鲨鱼娘「怒海狂涛」：半径 9m、水属性 70 伤害 + 6 击退；含氧量补到至少 65（只补不扣）、酸碱度拉回 50。
  - 骷髅人「骨刺风暴」：半径 8m、风属性 (55 + 骨密度×0.2) 伤害 + 5 击退；命中 ≥1 个敌人时骨密度 +8（上限 100）。
  - 没蓝 / 冷却中 / 死亡昏迷时 `cast_ultimate()` 返回 false 且不进冷却。
- 鲨鱼娘手动攻击：`player_spell_caster._process` 在骷髅人分支后加 `if HeroStats.hero_id == "shark": _shark_process(); return`
  （不再走自动施法）；`_shark_process`：J（`elemental_attack`）单按 / 按住，`_elemental_cd` 到点 → `_manual_attack(current_spell(), true, false)`
  + `SpellBook.cast_weapon_scrolls()`（吃攻速 / 水温冷却惩罚 / 蓝耗）。
- 新图标：`tools/gen_ult_icons.py` → `assets/ui/astrolabe/skill_o_shark.png`（海浪+鲨鳍）、`skill_o_skeleton.png`（放射骨刺），48×48。
- 测试：新套件 `hero_ult_test` 33 条（键位/HUD 标签；鲨鱼大招耗蓝 15/冷却 20/9m/70/克制火 ×2/含氧补到 65/已高不扣/酸碱回 50/没蓝不进冷却/O 槽走大招；
  骷髅大招 55+骨密度×0.2/风克水 ×2/8m/命中回骨 +8/没命中不回/密度 100→75/冷却走完可再放；鲨鱼手动攻击：不按不出手/按 J 出弹/按住连发/松开停火）。
  全量 2149 条 / 24 Godot + 2 Python 套件 0 FAIL。
- 文档：README 操作表、玩法教学（操作表 / 骷髅人 / 海洋）、关卡设计手册 §2.2/2.3、tests/README 新增 hero_ult_test 行。

### 2026-12-23 大招改成指向性远距离高伤光波（不再是主角圆心 AoE）

用户：大招不要从主角为圆心向四周的范围伤害，做成有指向性的、远距离的、高伤害的、类似光波。

- 新 `scripts/fx/ult_wave.gd`（`class_name UltWave`，组 `ult_wave`）：直线推进的月牙光波 `UltWave.spawn(origin, dir, element, damage, max_range, half_width, knockback, texture_path, on_first_hit)`：
  - 贴图上方 = 前进方向；贴地关卡躺平（Basis(UP, atan2(-dir.x,-dir.z)) * Basis(RIGHT,-90°)），游泳关卡正对相机（Basis(BACK, atan2(-dir.x, dir.y))）；
  - 速 26m/s，走满 max_range 自毁；每帧对 group enemy 判定：沿 dir 投影在波当前位置 ±2.6m、垂直距离 ≤ half_width 且未命中过 → 伤害×属性相克、沿 dir 击退，每个敌人只吃一次；首次命中回调 `on_first_hit`；
  - 新贴图 `assets/sprites/fx/ult_wave_water.png` / `ult_wave_bone.png`（96×96，tools/gen_ult_wave.py 生成）。
- `hero_stats.gd` 大招重写：`_ult_direction()` 朝 30m 内最近的敌人（同距离取先找到的），没敌人朝 `SpellCaster._facing`、再退 +X；
  - 鲨鱼娘「怒海狂涛」：130 伤害（水）、射程 24m、宽 4m、击退 8；施放即含氧补到 ≥65、ph 拉回 50；冷却 20s、蓝耗 15 不变。
  - 骷髅人「骨刺风暴」：伤害 90 + 骨密度×0.5（50→115、100→140，风）、射程 22m、宽 3.6m、击退 7；首次命中 → 骨密度 +8（`_on_skeleton_ult_hit`）。
  - 删掉旧 `_ult_aoe` 与 RADIUS 常量（不再四周 AoE）。
- 测试 `hero_ult_test` 33→40 条：鲨鱼光波（最近火怪 260、同线 15m 穿透 130、侧边 6m/背后/29m 外不受伤、波到尽头消失、含氧/ph、已高不扣、没蓝不进冷却、O 槽走大招）；
  骷髅光波（115、风克水 230 穿透、侧边/背后/射程外不受伤、命中回骨 +8（含自然回骨容差）、没打中不回、密度 100→140、冷却走完可再放）；
  手动攻击的“己方弹体”只数 MagicBolt 并在按下头 4 帧查（修敌人扔的石头混入 / 弹体已命中被回收的偶发）；全量 2160 条 / 24 Godot + 2 Python 套件 0 FAIL。
- 文档：玩法教学、关卡设计手册 §2.2/2.3、tests/README 同步成光波版。

### 2026-12-23 森林终点门新美术到位：六个维度全部换成新立绘

- 新交付：`build/Temple-Gates-Six.zip` → `assets/sprites/temple/gates/forest.png`（144×192 RGBA：金褐树干藤叶拱 +
  拱顶八芒金太阳徽记 + 翠绿星空漩涡 + 苔藓树根/小白花/石阶）；`docs/screenshots/forest_gate.png`（美术包 forest_preview.png）。
- `scripts/world/temple_gate.gd`：`_build_art()` 不再只给非森林用新美术 —— **按 `_art_dimension()`（source_dimension，
  空/forest → "forest"）取 `gates/<id>.png`，六个维度全都用 `PortalArt` Sprite3D**（广告牌 / alpha 裁剪 / NEAREST / 无阴影 /
  `pixel_size = 3.4/高`、`offset=(0,高/2)`）；只有未知维度/缺图才回退原版黄色门框 `GateMesh`（`_build_original_art`）。
  森林门封印中（`unlocked == false`）美术 `modulate = SEALED_ART_MODULATE (0.5,0.55,0.68)` 压暗、标签「圣殿」；
  `unlock()` 把 `_art.modulate` 恢复白色、标签「圣殿 · [F]」。其它维度不受影响。
- 测试 `temple_gate_choice_test` 48→52 条：森林门用 `PortalArt` + `forest.png`、不再有 GateMesh、封印中压暗且 unlocked=false、
  `unlock()` 后恢复原色；无来源调用方按森林取 `forest.png`；未知维度才回退 `GateMesh`。
- 文档：圣殿美术标准 §5（六门表格 + 森林行 + 实装说明 + forest_gate.png）、docs/README、关卡设计手册 §7.7、tests/README、交接文档。
- 全量 2160 条 / 24 Godot + 2 Python 套件 0 FAIL。

### 2026-12-23 平衡：角色伤害上调 + 沙漠/海洋难度各降一档

- 角色伤害：
  - `scripts/core/dimensions.gd` HEROES：沙尘弹 11→13、潮涌弹 12→14、泥浆弹 13→16、熔火弹 14→17、霜锥弹 12→14。
  - `resources/spells/`：basic_bolt 8→10、ember_bolt 14→17、gale_bolt 9→11、ice_bolt 12→14、magic_bolt 12→14。
  - `scripts/core/hero_stats.gd`：SHARK_ULT_DAMAGE 130→150、SKELETON_ULT_DAMAGE 90→105（骨密度 50→130、100→155）。
- 沙漠（`desert_level.gd` / `boss_robot.gd` / `robot_*.gd` / `boss_robot.tscn`）：
  - 普通小怪：spawn_interval 2.2→0.8 改 2.6→1.0；max_enemies 60→45；difficulty_power_max 0.9→0.65（强度到顶 ×1.65）。
  - 精英：新增 `ELITE_BASE_SCALE 0.85`、`ELITE_SCALE_STEP 0.10` → power_scale 0.85/0.95/1.05/1.15/1.25（原 1.0~1.6）。
  - 盾卫 bash 24→21、cd 5.0→5.5；重炮 shell 9→8、cd 2.6→3.0；刀轮 dash 22→19、cd 3.6→4.0；自爆 blast 28→24、fuse 1.1→1.2。
  - BOSS 铁骸巨像：HP 1100→900、contact 18→15、slam 28→23、barrage 9→8、charge 30→25、special_interval 4.2→5.0。
- 海洋（`ocean_level.gd` / `boss_octopus.gd` / `boss_octopus.tscn`）：
  - SECTIONS scale 1.0/1.2/1.4 → 0.85/1.0/1.15（怪数 8/10/12 不变）。
  - 克苏鲁大章鱼：HP 1300→1050、contact 16→13、tentacle 26→22、ink 9→7.5、ink_count 6→5、ink_speed 8→7、whirl 22→18、special_interval 4.4→5.2。
- 测试：`desert_test` 59→63、`ocean_test` 74→77、`hero_ult_test` 40→42（更新数值期望 + 新增角色伤害 / BOSS 招式 / 刷怪参数检查）；
  全量 2169 条 / 24 Godot + 2 Python 套件 0 FAIL。
- 文档：关卡设计手册 §2.2/2.3/§3/§7.1/§7.5/§7.6/§10、玩法教学、tests/README、交接文档同步新数值。

### 2026-12-23 收尾：AGENTS.md 定稿（结题提交用）

- 仓库全量检索确认**只有根目录一份 `AGENTS.md`**（无子目录分级文件）。
- 根 `AGENTS.md` 同步现状：测试套件数从旧文案「14 个 Godot 套件 + 1 个 Python 套件」改为「24 个 Godot 套件 + 2 个 Python 套件；
  断言基线见 tests/baseline.tsv」；「先跑这两条」→「先跑这几条」；补一句「本仓库只有根目录这一份 AGENTS.md」。
- 提交汇总稿（含提交说明 + 根 AGENTS.md 全文）生成在 `build/AGENTS_submit.md`（build/ 已 gitignore，不入库）。
