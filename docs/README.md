# docs/ —— 文档导航

按"想干什么"找。每个品类一个文件夹：

| 文件夹 | 放什么 |
| --- | --- |
| [design/](design/) | 策划与设计：玩法、关卡、机制、数值、路线图、立项材料 |
| [art/](art/) | 美术标准：角色、怪物、环境、UI、护法（4 份）、魔法殿堂 |
| [tech/](tech/) | 工程与协作：技术约定、开发指南、调试、ADR、技能文档 |
| [process/](process/) | 流程：打包、飞书同步 |
| [history/](history/) | 历史归档：旧版标准、退役方案、实验报告 |
| [reviews/](reviews/) | 评审：代码审查、怪物/UI 评审 |
| [screenshots/](screenshots/) | 所有截图与实机图（`make shots` 写这里） |

## 玩家向

| 文档 | 内容 |
| --- | --- |
| [玩法教学.md](design/玩法教学.md) | 操作、各维度核心机制与主角大招、圣殿选人与伤害加成、通用技巧 |
| [游戏说明.md](design/游戏说明.md) | 完整玩法与系统说明（含实机插图） |
| [游戏说明.pdf](design/游戏说明.pdf) | 上面那篇的 PDF 版 |

## 设计（design/）

| 文档 | 内容 |
| --- | --- |
| [设计说明.md](design/设计说明.md) | 生存数值、团队技能、元素/精神状态、出战组合、怪物属性 |
| [关卡设计手册.md](design/关卡设计手册.md) | 七个维度的关卡规则、节奏、难度旋钮 |
| [精灵与骷髅人机制.md](design/精灵与骷髅人机制.md) | 维度主角机制，含骷髅人的骨刀和手动骨刺 |
| [魔法书设计.md](design/魔法书设计.md) | 27 本魔法书与卷轴的设计 |
| [路线图.md](design/路线图.md) | 还没做的、故意没做的、下一步顺序 |
| [reppit/](design/reppit/) | RePPIT 四份报告：调研 / 方案 / 计划 / 测试 |
| [需求规格说明书.md](design/需求规格说明书.md) | 功能/非功能/数据/验收标准 |
| [可行性研究报告.md](design/可行性研究报告.md) | 8 章可行性分析 |
| [项目规划申报.md](design/项目规划申报.md) | 项目立项与规划 |

## 美术标准（art/）—— 一个品类一个文件夹

| 文档 | 内容 |
| --- | --- |
| [角色美术标准.md](art/角色美术标准.md) | 全身帧动画 15 FPS（当前主线） |
| [怪物美术标准.md](art/怪物美术标准.md) | 怪物帧契约：帧数、画布、帧率、offset |
| [森林环境美术标准.md](art/森林环境美术标准.md) | 森林地形、水面、桥面、摆件、空气墙 |
| [UI美术标准.md](art/UI美术标准.md) | UI Kit、配色、9-slice、状态、线框，以及[背包](screenshots/bag_case.png)与[武器附魔](screenshots/weapon_enchant.png)实机图 |
| [AI生图美术规范.md](art/AI生图美术规范.md) | 给 AI 出图的提示词与验收清单 |
| [全身帧生产流程.md](art/全身帧生产流程.md) | 从参考图到入库的流程 |
| [guardians/](art/guardians/) | **四位护法**：总则 + 树木 / 高阶魔法 / 灵魂 / 不死，各一份 |
| [halls/](art/halls/) | **魔法殿堂**：树 / 河 / 动物 / 秘法四种殿堂的美术标准 |
| [shrines/](art/shrines/) | **元素微精灵祭坛**：四元素立绘 + 获得加护的演出 |
| [沙漠机器人美术标准](art/robots/沙漠机器人美术标准.md) | 四种精英与铁骸巨像的[动作预览](screenshots/desert_robots.gif)和[实机图](screenshots/desert_lineup.png) |
| [污地、火山和冰川精英与首领](screenshots/elite_variants.gif) | 每行一个维度，从左到右为铁壁、重炮、割裂和铁骸巨像 |
| [海洋关卡美术标准](art/ocean/海洋关卡美术标准.md) | **立体的海（侧视 3D）**：海面/浅海/深海按世界 y 分层；新海面背景 + 水母/珊瑚蟹/鮟鱇鱼变体 + 新章鱼帧；[实机](screenshots/ocean_shallow.png) / [变体预览](screenshots/ocean_art_preview.png) / [BOSS](screenshots/ocean_boss.png) |
| [圣殿美术标准](art/temple/圣殿美术标准.md) | **3D 中殿**（SolarNave.glb：太阳罗盘地面 + 14 根立柱 + 玫瑰窗）、BOSS「六翼太阳审判者」、**六个维度的终点传送门新美术**（含森林新补画）；[实机](screenshots/temple_game_a.png) / [BOSS 近景](screenshots/temple_game_b.png) / [传送门](screenshots/temple_gates.png) / [森林门](screenshots/forest_gate.png) |
| [技能特效美术规范](art/fx/技能特效美术规范.md) | [近战](screenshots/desert_melee.png)和[远程](screenshots/desert_ranged.png)受击粒子、六种元素与团队技能演出 |

## 工程（tech/）

| 文档 | 内容 |
| --- | --- |
| [../GLOSSARY.md](../GLOSSARY.md) | 术语表：一项工作一种说法（`make terms` 会检查） |
| [技术约定.md](tech/技术约定.md) | 写代码前必读：2.5D 硬约定、扩展点、踩过的坑 |
| [开发指南.md](tech/开发指南.md) | 维度与地表贴图、主角、敌人、魔法书、UI、数值和测试的配置方法 |
| [调试模式.md](tech/调试模式.md) | 输入 `114514` 启用，F1 场景切换面板 |
| [adr/](tech/adr/) | 架构决策记录 |
| [demo/](tech/demo/) | 3D 低模对比 demo（退役方案，仅参考） |
| [skills/](tech/skills/) | 像素资产验收等技能文档 |
| [AGENTS.md](AGENTS.md) | `docs/` 模块给 AI 代理的文档约定（索引/链接/术语/风格） |

## 流程（process/）

| 文档 | 内容 |
| --- | --- |
| [交接文档.md](process/交接文档.md) | 新人接手入口：现状、代码地图、美术管线、已知问题、检查清单 |
| [打包说明.md](process/打包说明.md) | Windows 单文件导出流程 |
| [飞书同步说明.md](process/飞书同步说明.md) | 把 md 同步到飞书云文档（含知识库读法） |
| [作业材料索引.md](process/作业材料索引.md) | 课程作业评分项 (1)~(9) 对应的证据文件与数字 |
| [代码规模统计.md](process/代码规模统计.md) | 有效代码行统计（`tools/code_stats.py` 生成） |
| [测试覆盖报告.md](process/测试覆盖报告.md) | 测试框架/断言基线/静态模块覆盖估算（`tools/test_coverage_estimate.py` 生成） |
| [安全扫描报告-2026-12-27.md](process/security/安全扫描报告-2026-12-27.md) | SAST / SCA / 密钥扫描 / 提示词注入的真实工具输出与审计结论 |

## 历史（history/）

| 文档 | 内容 |
| --- | --- |
| [美术标准_分件旧版.md](history/美术标准_分件旧版.md) | 旧的分件 rig 规格（归档） |
| [3D低模Demo.md](history/3D低模Demo.md) | 已退役的 3D 低模方案 |
| [实验-使用与创建技能skill-完成.docx](history/实验-使用与创建技能skill-完成.docx) | 课程实验报告 |

## 评审（reviews/）

| 文档 | 内容 |
| --- | --- |
| [代码审查报告-2026-12-02.md](reviews/代码审查报告-2026-12-02.md) | 外部代码审查 + 修复台账（已修 / 误判 / 暂缓） |
| [2026-11-23-monster-ui-review.md](reviews/2026-11-23-monster-ui-review.md) | 怪物与 UI 专项评审 |
| [安全审查报告-2026-12-07.md](reviews/安全审查报告-2026-12-07.md) | Semgrep 安全审查 + 修复台账（action pin / 动态 URL / 依赖清单） |

## 截图（screenshots/）

战斗界面 · [常态](screenshots/hud_forest.png) · [越界与冷却](screenshots/hud_alert.png) · [三表盘动态演示](screenshots/hud_dials.gif)

[森林地面与植被实机图](screenshots/forest_terrain.png)（原版 Sylwen）

实机图、UI 线框、参考包截图都在这里；`make shots` 会往这里写。
引用的写法：`![说明](screenshots/xxx.png)`（从 docs/ 下的文档看）。
