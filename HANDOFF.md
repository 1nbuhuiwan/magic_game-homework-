# 交接文档 · 2026-10-09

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

自检脚本：`tools/_shop.tscn`（魔法铺 + 武器附魔 + 装卷轴/按 K）、
`tools/_boss.tscn`（关卡 BOSS 血条 + 普攻带动法器卷轴 + 按 K 放卷轴）。

## 普攻弹幕：扇形 → 圆

升级不再一上来就把弹幕铺成一整圈，而是**从一束扇形慢慢张开**：
3 发 65°、7 发 163°、11 发 262°，**到 15 发正好接成一整圈 360°**；
之后继续加发数只是"圈更密"，封顶从 15 发提到 **21 发**（20 级到顶）。

- 曲线全在 `scripts/core/progression.gd`：`ring_spread_radians()` 管总张角、
  `pellet_step_radians()` 管相邻间隔。发数永远是奇数，所以**最中间那一发
  永远正对瞄准方向**（施法那边按 `i - (count-1)/2` 居中铺）。
- 接成圈之后间隔改按发数等分 —— 再按 (发数-1) 分的话首尾两发会在正后方叠住。
- 自检：`tools/_prog.tscn` 打印整条曲线并断言不倒退、15 发成圈、封顶 21 发。
  `tools/_shotgun.tscn` 强制在 2/6/14/22 级各放一次弹幕拍图（写到 user://）。

## 维度（新的开局界面）

开局界面从「选法师」换成了「**选维度**」：`scenes/ui/dimension_menu.tscn`
（`project.godot` 的 `run/main_scene` 已指过去）。只做了最朴素的一版 ——
文字 + 按钮，没有立绘和背景。

- 维度表在 `scripts/core/dimensions.gd`（autoload `Dimensions`），加一行就多一个按钮。
  现在 9 个：森林·精灵 / 沙漠·骷髅人 / 海洋·食人鱼 / 沼泽·泥人 / 火山·火焰人 /
  冰川·冰人 / 天空·鸟人 / 地下城·鼠人 / 圣殿·最终 BOSS。
- 分流：`flow = "pick"`（森林）→ 走原来的两步选人（`main_menu` → `blessing_menu`）；
  其余 `flow = "straight"` → **不进选人，直接开一局**。
- **圣殿锁着**（`locked`）：它是最终 BOSS 的地方，暂不作起点。
- 「继续游戏」搬到了维度界面；`pause_menu` / `death_screen` 的「回主菜单」也改指维度界面。
- 维度会存档（`save_system.gd` 的 `dimension` 字段）。

「沼泽·泥人」这个名字是按语意猜的，改 `dimensions.gd` 一行即可。
自检：`tools/_dim.tscn`（9 个维度、圣殿锁着、森林/沙漠分流通路）。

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
  自检 `tools/_dimshots.tscn`（七个维度各进一次拍图）、`tools/_dim.tscn`。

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
  ⚠️ **K 的方向也从“前方锥”里挑**（见文末 2026-10-10 的修复）。
  `AIM_CONE_DEGREES = 100°`：正后方打不到，锥里一个敌人都没有才朝 `_facing` 空挥，
  弧光绝不甩到角色背后。（本节原来写“必须朝最近的敌人”，那正是用户报的“特效出现在角色背后”的根因。）
- **斩击特效**：`scripts/fx/slash_fx.gd` + `assets/sprites/slash.png`
  （`tools/gen_slash_fx.py` 画的一道月牙弧）。用**平铺的四边形**而不是广告牌 ——
  广告牌转不了方向，而斩击得看出朝哪边砍。贴图里的"上"= 攻击方向。
  ⚠️ `ARC_RADIUS_RATIO` 是"月牙落在贴图半径的哪个位置"，改贴图尺寸时要跟着改，
  不然弧光会离主角太远或太近。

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

自检 `tools/_skeleton.tscn`（30 项：减伤曲线、骨折、骨龄、凡人的攻守切换，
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

## 2026-10-10 修复：月牙弧光甩到角色背后（用户报了三轮的那个）

**现象**（用户原话）：沙漠维度（骷髅人）。向右攻击时，**左边 / 角色背面**出现一个很大的月牙特效；
走远了它不跟人、过一会又来。三轮描述一致。

**根因**：`scripts/player/player_spell_caster.gd` 挑目标的 `_nearest_enemy()` **完全不看主角朝向**。
主角朝右走（贴图朝右）时，背后追上来的小怪就是“最近的敌人”，自动近战选中它，2.6m 的月牙整个甩到背后 ——
表现就是“我朝右打，左边冒出来一个大特效，还出现在角色背面”。
`5c27ddf`（把 K 改成“永远朝最近的敌人”）反而把这条错误规则钉得更死。
之前三轮修改（SWEEP、空挥方向、SkillRing 贴地）都没碰“谁近打谁”这点，所以现象一直在。

**修法**（都在 `player_spell_caster.gd`）：

- 新增 `AIM_CONE_DEGREES := 100.0` + `_nearest_enemy_in_cone()`：只挑**前方锥（正面 200°）**内最近的敌人。
- 自动近战（骨刀）只砍锥内目标；锥外目标交给骨刺弹体（小弹体朝后飞不刺眼）。
- 手动 K 也只从锥内挑；锥内没人就朝 `_facing` 空挥 —— **弧光不再甩向背后**。
- 弹体自动施法用 `_aim_enemy()` = 前方锥内最近 > 全场最近，所以不会“背对着怪不还手”。

**取舍（有意为之）**：正后方（180°）现在**砍不到**，只能吃骨刺；想用骨刀换骨密度就得转身朝前。
嫌太挑就调 `AIM_CONE_DEGREES`：80 = 更挑，120 = 更宽松，180 = 又回到“谁近打谁”的病。

**验证**：新增测试台 `tools/_slashback.tscn`（进沙漠、主角原地朝 +X，可复现 before/after）。

```bash
cd /Users/Admin/Documents/codex_game
/Applications/Godot.app/Contents/MacOS/Godot --path . tools/_slashback.tscn
```

| 场景 | 修复前 | 修复后 |
| --- | --- | --- |
| A 前方 2.4m + 背后 2.0m 都有怪（都在挥刀范围内） | 9/9 次弧光朝**背后**（FAIL） | 9/9 次朝**前方**（PASS） |
| B 只剩背后一只怪，按 K | 朝背后（FAIL） | 朝朝向空挥、不朝背后（PASS） |
| C 场上没敌人，按 K | PASS | PASS |
| D 只剩背后一只怪，自动攻击 | 6/7 次朝背后（FAIL） | **0 次朝背后**（PASS） |

回归：`_skeleton` 47 PASS、`_dim` 15、`_prog` 4、`_shop` 20，全 0 FAIL；
七个场景（dimension_menu / main_menu / blessing_menu / dimension_level / town / room / main）0 SCRIPT ERROR。

**别再做的**：不要为了“让 K 一定打得到怪”把目标换回 `_nearest_enemy()` —— 那等于把弧光又送到角色背后。

> 环境坑（写给下一个 AI）：这台机器上 `user://` 写盘是失败的（`Failed to open user://logs/...`），
> 自检截图要写 `res://` 或绝对路径，否则你以为存了图其实没有（上一轮“过期截图”就是这么来的）；
> 另外**把中文塞进 bash 命令会被这个 shell 弄坏**（heredoc / printf 都会），
> 要写中文文件就用 `ego_script` 里的 `import("node:fs")` 写临时文件，再用 ASCII 命令 `cat` 拼进去。
