# tests/ —— 自动测试

一个入口：`bash tests/run.sh`（或 `make test`）。它按顺序在**独立进程**里跑每个套件
（套件自己 `quit()`），汇总 `TEST PASS / TEST FAIL` 行，最后给出退出码。

```
tests/
├── run.sh                 统一入口（发现套件、跑、汇总、比对基线）
├── baseline.tsv           每个套件期望的断言条数
├── support/
│   └── screenshot.gd      截图兜底（无头模式拿不到图就跳过，不中断测试）
└── suites/
    └── <能力>_test.tscn   一个套件 = 一个场景（+ 同名 .gd）
```

## 接缝（seam）与套件

测试只打在**接缝**上：调用方和测试跨越同一个接口，不测私有实现。下面这张表就是
"我们决定保护什么、不保护什么"。加新套件前先想清楚它保护的是哪条接缝。

| 套件 | 保护的接缝 | 覆盖 | 不覆盖 |
| --- | --- | --- | --- |
| `input_map_test` | `project.godot` 的 InputMap ⇄ README 操作表 | 17 个动作的按键、冲突、僵尸动作 | 手柄、运行时改键 |
| `progression_test` | `Progression` 的升级曲线 | 发数/张角/间隔单调、15 发成圈、封顶 21 | 实际手感 |
| `projectile_test` | 弹体与受击反馈 | 弹速成长、防穿透、普通弹与元素弹、金属碎屑、无效及致死命中、粒子上限与回收 | 实机配色和帧率 |
| `skeleton_test` | 骷髅人、角色动画与攻击输入 | 移动朝向、手动骨刺、近战、骨密度、骨折、骨龄、凡人攻守切换 | 具体数值手感 |
| `shark_test` | `HeroStats`（鲨鱼娘）+ 海洋关卡接线 | 含氧/水温/酸碱耦合、Q、酸液、真实关卡帧内变化；**含氧新规**：游动补氧封顶 65、越靠海面越高（可过 65 吃气泡病）、深海不含面补氧且过量氧压回 65/不算气泡病 | 屏幕扭曲的观感 |
| `ocean_test` | 海洋关卡（侧视 3D · 游泳模式） | 正侧视摄像机/无贴地平面、W/S 在 X/Y 平面上下游（z 恒 0）、深度分段与倍率（海面 0.7 / 水里 1.2 / 深海移速 0.55）、普通怪会沿 y 追人且被拦在浅海边界、每段刷怪只在海面浅海、海流屏障只挡玩家、三段推进、BOSS 克苏鲁大章鱼的蓄势/墨汁弹幕/触手/漩涡/二阶段、清空后圣殿门、存档（推进段 / BOSS 血）、离关复位 | 帧动画观感、触手判定精度 |
| `swamp_test` | `HeroStats`（泥人） | 泥量吸收、干湿两头罚、养分烤干、Q+减速 | 泥沼的视觉表现 |
| `melee_combat_test` | 玩家近战判定（扇形扫击） | 前后方向、空挥、受击点、火星方向与短斩痕、粒子清理 | 主观打击感 |
| `shop_enchant_test` | 魔法铺 / 背包 / 武器附魔 | 祝福卷轴、出战位与附魔槽装卸、满栏提示、悬停与焦点详情、全库存边界、逐层退出、施法与存档往返 | 美术观感与实际字体渲染 |
| `dimension_flow_test` | 维度界面 → 关卡的路由 | 维度数量、森林分流、存档、维度主角挂载、HUD 表盘切换；**通关 1 个维度后圣殿卡可点 → 进 `temple.tscn` 并带已通关维度的主角** | 各维度的玩法深度 |
| `skill_fx_test` | 技能特效 | 六属性弹命中后生成对应元素的粒子（组 `hit_fx`）；牧师/战士/勇者激活后生成 heal/berserk/burst 演出（组 `skill_fx`） | 特效的视觉观感、粒子数量 |
| `desert_test` | 沙漠关卡 | 3 分钟时长、第 30/60/90/120/150 秒各出一只机器人精英（顺序/强度/不贴脸）、四位精英的杀法倍率、到点 BOSS 登场、处决打断蓄势、打死 BOSS 清空+圣殿门+通关标记、精英/BOSS 进度存档 | 帧动画观感、BOSS 的远程弹道精度 |
| `temple_gate_choice_test` | 圣殿门交互 | 森林四力+四护法后按 F 弹两个选项；**沙漠、海洋（打完三段+BOSS，右端海面）出现的门同样两个选项**；选①进圣殿（记来源/主角）、选②回选关界面并标记对应维度已通关；**终点门美术**：五个非森林维度换新立绘（PortalArt 广告牌/alpha 裁剪/3.4m/脚底对齐），森林与无来源调用方仍是原版 GateMesh（用 holder 当 current_scene，切场景不打断测试） | 门的数值门槛 |
| `guardian_arena_test` | 森林殿堂 + 四护法 | 四处殿堂给力量、四护法各自的击杀条件（偷法术枯死 / 法力空档 / 净化现形 / 结界闭门）、进入祭坛退怪升屏障、四力+四护法开门、门前两选项 | 护法数值平衡、真实手感 |
| `hud_test` | 战斗界面 | 三表盘布局和越界、升级恢复、生命法力、技能冷却、书位切换、专属数值 | 配色、遮挡、实际字体渲染 |
| `impact_test` | 敌人受击与经验拾取 | 命中停顿、击退、抗性、恢复追击、吸附、升级、首领即时结算 | 主观手感与音色 |
| `combat_regression_test` | 战斗生命周期（审查 S1-S4） | 尸体不打人不挨刀、近战不重复计击杀、领域减速会恢复、处决打断哥布林/魔兽/BOSS 蓄力 | 伤害数值平衡 |
| `mapgen_test` | `forest_map.gd` 随机生成器 | 同种子同图、两点分居两侧、路线曲折、路宽、林带跟着路走、河/桥位置、刷怪安全性、殿堂/祭坛/宝箱/树的位置 | 画面观感 |
| `forest_level_test` | 森林关卡 | K/J 攻击语义、按 K 放卷轴、刷怪不落水、小地图边界、桥面不摆薄板、原版角色与怪物、新地表与植被 | 关卡手感、BOSS 流程 |
| `temple_level_test` | 圣殿关卡 | 进度/难度/维度能力；**圣殿解锁**（0 关锁着、清 1 关解锁且可选）；**新 3D 地图**（SolarNave 152+ 网格、罗盘贴图、无旧草地/摆件、正对中殿机位、四壁、小地图边界）；**六翼太阳审判者**（temple 变体美术、帧表、血量/位置、砸锤/咆哮命中与击退、通关记录） | 专属 BOSS 特化内容（简易版） |
| `monster_contract_test` | 怪物动画契约 | 全部怪物 + 圣殿 BOSS `boss_seraph` + 海洋变体（slime/goblin/beast 的 `ocean`）的帧数、画布、帧率、offset 与 pixel_size | 动画美术质量 |
| `debug_mode_test` | 调试模式 | 开关、面板、场景切换、暂停恢复 | — |
| `save_system_test` | `SaveSystem` 公开接口 | 存/读往返、坏档、版本不匹配、checkpoint_level、删档 | 关卡里的位置还原（需要真关卡） |
| `tools/_feishu_sync_test.py` | 飞书共用的 HTTP 传输层 | 离线验证请求协议 | 飞书服务 |
| `tools/_feishu_docs_test.py` | `tools/feishu_docs.py`（Python） | 假 CLI 下的创建/更新/URL 稳定/状态文件 | 真实飞书 API |

> 为什么 Python 套件留在 `tools/`：它用 `importlib` 按**同目录**加载被测模块，
> 挪走会改变导入语义。它同样由 `run.sh` 发现并执行（`tools/*_test.py`）。

## 封闭性（同样输入 → 同样结果）

跑测试不依赖本机状态：

- `run.sh` 先问引擎 `user://` 在哪，**每个套件开跑前清掉** `save_slot_*.json` / `temple_progress.json`，
  全部跑完再**恢复原样**（`trap` 保证中途失败也会恢复）。想保留现场：`TEST_KEEP_STATE=1`。
- 引擎版本必须和 `project.godot` 的 `config/features` 一致，否则直接退出码 2
  （`ALLOW_ENGINE_MISMATCH=1` 可放行，但结果可能不同）。
- Python 套件只用临时目录和假 CLI，不联网。

## 加一个套件

1. 新建 `tests/suites/<能力>_test.tscn` + 同名 `.gd`（可以先抄 `progression_test`，
   它最短）。
2. 脚本 `extends Node`，在 `_ready()` / `_process()` 里断言，每条断言打印一行：
   ```gdscript
   print(("TEST PASS  " if ok else "TEST FAIL  ") + label)
   ```
   跑完 `print("PROBE DONE fails=" + str(_fails))` 再 `get_tree().quit()`。
3. 需要截图的话用 `Shot.shot(self, "user://xxx.png")`（不要直接 `save_png`）。
4. `bash tests/run.sh <新套件名>` 单跑；全绿后 `make baseline` 把条数写进基线。

## 基线：为什么需要它

`tests/baseline.tsv` 记着每个套件**应该**有多少条断言。没有它，"测试全绿"可能只是
"测试根本没跑起来"——历史上真出过：某个 hero 的 tick 没接到 `_process`，而测试直接调私有
函数，于是全绿却功能失效。条数对不上时 `run.sh` 以退出码 2 结束，提醒你确认。

运行器遇到 Godot 脚本报错或进程异常退出会判失败，失败时保留原有基线。

- 有意增删断言：`make baseline`
- 只是本地试验：`bash tests/run.sh <套件>`（单跑不比对基线）
