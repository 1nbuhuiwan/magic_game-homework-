# skills/ —— 项目自编技能（Agent Skills）

本目录是本项目自编、可复用的 SKILL.md 技能（不是第三方拷贝），每个技能都是「元信息 + 何时使用 + 输入 + 多步骤工作流 + 护栏 + 输出契约」的完整格式，并在护栏/示例里引用本仓库真实文件与命令。

| 技能 | 何时加载 | 复杂度 |
| --- | --- | --- |
| [godot-headless-test-suite](godot-headless-test-suite/SKILL.md) | 新增/修改 Godot 无头测试套件、更新断言基线 | 多步骤 + 条件分支 + 去抖动规则 |
| [godot-balance-tuning](godot-balance-tuning/SKILL.md) | 改主角/敌人/关卡数值（伤害、血量、冷却、倍率、难度） | 数据源定位→测试→文档→扫描联动 |
| [godot-pixel-asset-acceptance](godot-pixel-asset-acceptance/SKILL.md) | 接收新像素美术包（UI/环境/角色/门），验收、导入、接线、截图 | 标准→盘点→导入→接线→截图→回归 |
| 参考 | [godot-pixel-asset-acceptance/references/](godot-pixel-asset-acceptance/references/) | 验收命令与资产检查清单（按需加载） |

## 格式约定
- 目录名 = 技能名（小写连字符）；入口文件名固定 `SKILL.md`；前置元信息（YAML front matter）必须有 `name` 与 `description`（说明触发场景）。
- 正文固定小节：`何时使用` / `不适用` / `输入` / `工作流` / `护栏` / `输出`（可加 `验收标准`）。
- 按需加载：主文件只放流程与护栏，长参考放 `references/*.md`；不要把全部内容塞进一个巨型文件。
- 新增技能：在 `skills/README.md` 的表里登记一行；`make check` 会检查相对链接/格式/术语。
- 项目里原有的课程实验版技能仍保留在 [docs/tech/skills/](../docs/tech/skills/godot-pixel-asset-acceptance/skill.md)（历史参考）；现行版本以此处 `SKILL.md` 为准。

## 验证
```bash
make check                                   # 文档链接 / 术语 / 风格
ls skills/*/SKILL.md                          # 每个技能都有入口文件
```
