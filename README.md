# Mage Odyssey（法师奥德赛）

2.5D 俯视角割草 RPG。引擎 **Godot 4.7.2**，目标平台 PC（Windows x86_64）。
画面方案固定为：**3D 场景 + 2D 广告牌精灵 + 45° 固定俯视相机**（《饥荒》那一路的观感）。

游戏从**选维度**开始：一共七个维度，每个维度一位专属主角 + 一整套专属玩法数值。
森林（精灵）走「选初始微精灵」一步选人，其余维度直接开一局。
已经做完整的主角：**精灵（森林）、骷髅人（沙漠）、鲨鱼娘（海洋）、泥人（污地）**。

差异化玩法是**「每个维度一套生存数值」**：割草类普遍没有资源压力，这里把《饥荒》那套
状态管理压进了快节奏战斗 —— 你的输出会推动自己的数值，数值出界了会以各种方式罚你。
森林是温度 / 湿度 / 精神；沙漠是骨密度 / 骨龄 / 重生；海洋是含氧量 / 水温 / 酸碱度；
污地是泥量 / 湿度 / 养分。设计细节见 [docs/设计说明.md](docs/design/设计说明.md)。

[森林实机图](docs/screenshots/forest_terrain.png)中，土路、草地、草簇和树木使用新素材。主角、怪物和建筑沿用原版。

## 战斗界面

[森林实机图](docs/screenshots/hud_forest.png)中，左上显示生命、法力和经验，左下三表盘的绿色区间代表当前耐受范围。
[表盘动态演示](docs/screenshots/hud_dials.gif)展示六种越界提示。底部技能键和冷却秒数分开显示，右下只在装备魔法书或卷轴后显示书位。

## 背包与魔法书

按 **B** 打开[背包](docs/screenshots/bag_case.png)，把鼠标移到书或卷轴上查看详情。
魔法书和普通卷轴共用六个出战位。点击物品装备，点击出战位卸下，装备时不会消耗卷轴。
点击法杖或祝福卷轴进入[武器附魔](docs/screenshots/weapon_enchant.png)，可在三个槽位中装卸祝福卷轴。按 **Esc** 逐层返回。

## 战斗与拾取

沙漠每 30 秒出现一台精英机器人，依次为铁壁、重炮、割裂、爆裂和强化后的铁壁。坚持三分钟后迎战铁骸巨像。
查看[沙漠机器人实机图](docs/screenshots/desert_lineup.png)和[五种机器人的逐帧动作](docs/screenshots/desert_robots.gif)。

怪物受到[近战](docs/screenshots/desert_melee.png)或[远程](docs/screenshots/desert_ranged.png)攻击时会出现受击粒子。骨刀空挥不会触发。

普通怪受到有方向的击退时短暂停顿，随后按抗性退开。击杀后靠近 4.5 米内的经验球即可吸附，
离得远的经验球等 12 秒再飞回。拾取后才结算经验，首领和护法的奖励直接到账。

## 快速开始

需要 **Godot 4.7.2**（标准版，不需要 .NET）。

```bash
make import      # 首次 clone / 换机器：先导入资源（生成 .godot/）
make run         # 起游戏
make check       # 静态检查（术语 / 文档引用 / 风格 / 脚本编译）
make ci          # check + 全量测试（推之前跑这个）

# 没有 make 的话，等价于：
# $GODOT --headless --path . --import
# $GODOT --path .

# 约定：文档里单独跑一个场景/带参数时统一写 $GODOT，
# macOS 默认值就是 Makefile 里的 /Applications/Godot.app/Contents/MacOS/Godot。
```

也可以 `open -a Godot .` 用编辑器打开，按 F5 运行。

## 跑测试

全部自动化测试都走一个入口（CI 跑的就是这一条）：

```bash
make test                  # = bash tests/run.sh
bash tests/run.sh forest   # 只跑名字里含 forest 的套件
bash tests/run.sh --list   # 列出所有套件
```

- 测试套件在 [tests/suites/](tests/suites/)，一个能力一个套件；每个套件自己打印
  `TEST PASS / TEST FAIL` 行，由 `tests/run.sh` 汇总。
- **无头可跑**：截图不是断言的一部分（[tests/support/screenshot.gd](tests/support/screenshot.gd)
  拿不到渲染上下文就跳过），所以本机 `--headless` 和 CI 的 Ubuntu 结果一致。
- 断言条数记在 [tests/baseline.tsv](tests/baseline.tsv)：某个套件悄悄少跑了一半断言也会被
  抓出来。改了测试就 `make baseline`。
- 失败日志写在 `tests/.artifacts/`（已 gitignore）。
- **封闭**：引擎版本必须匹配 `project.godot`（4.7.x）；每个套件开跑前清空 `user://` 的
  存档/圣殿进度、跑完恢复 —— 同样输入永远同样结果，也不动你本地的存档。
- 静态检查一条命令：`make check`（`terms` / `docs-check` / `style` / `lint-scripts` 四项）。
- CI：[ci/tests.yml](ci/tests.yml)（GitHub Actions：装 Godot 4.7.2 无头版 → 导入资源 → 跑全量）。
  它现在放在 `ci/` 而不是 `.github/workflows/`，因为推送 workflow 文件需要带 `workflow`
  scope 的 token；启用方法写在文件头（搬过去即可）。

测试覆盖了哪些接缝（seam）、哪些不覆盖，写在 [tests/README.md](tests/README.md)。

## 操作

| 按键 | 作用 |
| --- | --- |
| WASD / 方向键 | 移动（按相机换算，按"上"就是画面里往上走） |
| **Shift** | 闪避；敌人泛白蓄势时按 = 处决 |
| **F** | 交互（NPC、石碑、门） |
| **N / M / I** | 恢复（回血）/ 力量（增伤）/ 范围爆发 |
| **O** | 放出战格里的魔法书（2026-12-23 由 E 改到 O）；**鲨鱼娘 / 骷髅人是大招**（怒海狂涛 / 骨刺风暴） |
| **K** | 放出战格里的普通卷轴；**森林是普攻**；**骷髅人是挥骨刀** |
| **J** | 森林释放元素攻击，骷髅人发射骨刺，**鲨鱼娘手动发射潮涌弹**。点按一轮，按住连发，松开停火 |
| **Q** | 维度主角的专属技能 |
| **R** | 战斗中切到下一个非空出战位 |
| **B** | 打开或关闭背包 |
| **Tab** | 切换元素加护（森林）/ 切换护法者 |
| 滚轮 | 拉近拉远（森林里没有缩放） |
| Esc | 暂停 / 取消（对话、背包中） |
| F5 / F9 | 快速存档 / 读档 |

骷髅人仍会在近身时自动挥刀，也可以按 **K** 主动挥刀。远程骨刺只在按 **J** 时发射。
[tests/suites/input_map_test.tscn](tests/suites/input_map_test.tscn) 会把它和
`project.godot` 的 InputMap 逐条对一遍 —— 改键位要同时改表、改测试。

## 仓库结构

```
project.godot           Godot 工程入口（唯一的配置真相）
assets/                 美术、字体、UI Kit、音效（程序化生成的也在这里）
data/                   对话等纯文本数据（json）
resources/              法师 / 法术等 .tres 数值档案
scenes/                 场景（world / enemies / player / ui / town …）
scripts/                游戏代码（core 单例层 / player / enemies / ui / world …）
tests/                  自动测试：suites/ 套件、support/ 辅助、run.sh 入口、baseline.tsv
tools/                  开发工具：美术生成器、截图/预览、飞书同步（不放测试）
docs/                   设计、标准、流程与历史文档（见下方索引）
.github/workflows/      CI
```

约定：

- **`tests/` 里只放测试，`tools/` 里只放工具。** 测试场景命名为 `<能力>_test.tscn`，
  由 `tests/run.sh` 自动发现，不需要手动登记。
- **测试不写仓库文件。** 截图落到 `user://`，要更新 `docs/` 里的图请显式跑
  `make shots`（那是工具，不是测试）。
- **游戏代码不引用 `tests/` 和 `tools/`。** 依赖方向永远是 `scripts → 引擎/资源`，
  测试和工具在箭头外侧。

## 文档索引

| 想了解 | 看这里 |
| --- | --- |
| 怎么玩（一页版） | [docs/玩法教学.md](docs/design/玩法教学.md) |
| 完整玩法与系统 | [docs/游戏说明.md](docs/design/游戏说明.md) |
| 数值/技能/怪物的设计 | [docs/设计说明.md](docs/design/设计说明.md) |
| 关卡与地图设计 | [docs/关卡设计手册.md](docs/design/关卡设计手册.md) |
| 每个维度主角的机制 | [docs/精灵与骷髅人机制.md](docs/design/精灵与骷髅人机制.md) |
| 魔法书 | [docs/魔法书设计.md](docs/design/魔法书设计.md) |
| **给代理的操作手册** | [AGENTS.md](AGENTS.md) |
| 加功能/加测试的配方 | [docs/开发指南.md](docs/tech/开发指南.md) |
| 术语表（一项工作一种说法 + 旧称对照） | [GLOSSARY.md](GLOSSARY.md) |
| 写代码前必读的坑 | [docs/技术约定.md](docs/tech/技术约定.md) |
| 调试模式（F1 场景切换） | [docs/调试模式.md](docs/tech/调试模式.md) |
| 打包导出 | [docs/打包说明.md](docs/process/打包说明.md) |
| 美术标准 | [docs/美术标准.md](docs/art/角色美术标准.md)、[docs/UI美术标准.md](docs/art/UI美术标准.md)、[docs/森林环境美术标准.md](docs/art/森林环境美术标准.md)、[docs/怪物美术标准.md](docs/art/怪物美术标准.md)、[docs/AI生图美术规范.md](docs/art/AI生图美术规范.md) |
| 还没做的 / 下一步 | [docs/路线图.md](docs/design/路线图.md) |
| 架构决策记录（ADR） | [docs/adr/](docs/tech/adr/) |
| 课程作业用的 skill | [docs/skills/](docs/tech/skills/) |
| RePPIT 报告（调研/方案/计划/测试） | [docs/reppit/](docs/design/reppit/) |
| 全部文档导航 | [docs/README.md](docs/README.md) |

交付/过程文档：《可行性研究报告》《需求规格说明书》《项目规划申报》在 `docs/` 下
（md + docx 各一份），课程实验报告 `docs/实验-使用与创建技能skill-完成.docx`。

## 贡献

提交前跑 `make test`；测试怎么写、接缝怎么选见 [CONTRIBUTING.md](CONTRIBUTING.md)。
