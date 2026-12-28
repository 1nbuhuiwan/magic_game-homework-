# AGENTS.md · 给在这个仓库里干活的代理

> 一句话：**Godot 4.7.2 + GDScript 的 2.5D 割草游戏**（Mage Odyssey）。
> 这份是操作手册；领域词汇在 [GLOSSARY.md](GLOSSARY.md)，写代码的硬约定在
> [docs/tech/技术约定.md](docs/tech/技术约定.md)，"加东西的配方"在 [docs/tech/开发指南.md](docs/tech/开发指南.md)。

## 0. 先跑这几条

```bash
make import   # 首次 clone / 换机器：导入资源（生成 .godot/）
make check    # 静态检查：术语 / 文档引用 / 风格 / 脚本编译
make test     # 全量测试（24 个 Godot 套件 + 2 个 Python 套件；断言基线见 tests/baseline.tsv）
make ci       # = check + test（CI 跑的就是这一条）
```

只要一个套件：`make test-one SUITE=forest`（关键词匹配，不用记全名）。

> 根 `AGENTS.md` 是总手册；**模块级约定**见各主要目录的 `AGENTS.md`（`scripts/` 及子目录、`tests/`、`tools/`、`docs/`、`scenes/`、`assets/`、`resources/`、`data/`、`ci/`）。评审规范见 [review/README.md](review/README.md)，自编技能见 [skills/README.md](skills/README.md)，CodeBuddy 规则见 [.codebuddy/README.md](.codebuddy/README.md)。

## 1. 完成定义（Definition of Done）

- [ ] `make check` 绿、`make test` 绿；
- [ ] 改了行为 → 对应的测试套件有断言（只测接缝，不测私有实现）；
- [ ] 改了测试 → `make baseline` 更新 `tests/baseline.tsv`；
- [ ] 文档同步：`README.md` / `docs/README.md` 索引 / `GLOSSARY.md` 术语；
      旧版内容加「旧版」横幅，历史文档加「历史文档」横幅（不改写正文）；
- [ ] 提交信息中文、一句话、一个主题；**不要 `git add -A`**（只加自己动过的文件）；
- [ ] 仓库里不留临时脚本与截图（临时工具用完删，截图进 `docs/` 或 `user://`）。

## 2. 目录地图与边界

| 目录 | 放什么 | 不许放什么 |
| --- | --- | --- |
| `scenes/` | 场景（world / enemies / player / ui / town） | 业务逻辑（写进 scripts） |
| `scripts/` | 游戏代码（core 单例 / player / enemies / ui / world …） | 测试、工具 |
| `assets/` `resources/` `data/` | 美术、数值档案、纯文本数据 | 代码 |
| `tests/` | 套件（`suites/`）、辅助（`support/`）、`run.sh`、基线 | 游戏逻辑 |
| `tools/` | 美术生成器、截图/预览、检查脚本、飞书同步 | 测试套件 |
| `docs/` | 设计、标准、流程、历史、安全扫描报告（`process/security/`） | 会过时的"当前状态"（放 README） |
| `ci/` | GitHub Actions 测试配置 `ci/tests.yml`（启用方法见文件头） | — |
| `review/` | 项目评审规范（工程规范，按模块/场景拆分 + 索引） | 项目业务代码 |
| `skills/` | 自编技能（`SKILL.md` + `references/`，可按需加载） | 第三方技能拷贝 |
| `.codebuddy/` `.cursor/` `.github/` | AI 代理规则配置（CodeBuddy 规则 / Cursor 规则 / Copilot 指令） | 密钥、令牌 |

模块级 `AGENTS.md`：`scripts/AGENTS.md`（下含 `core/` `player/` `enemies/` `world/` `ui/AGENTS.md`）、`tests/AGENTS.md`、`tools/AGENTS.md`、`docs/AGENTS.md`、`scenes/AGENTS.md`、`assets/AGENTS.md`、`resources/AGENTS.md`、`data/AGENTS.md`、`ci/AGENTS.md`。

**依赖方向**：`scripts → 引擎/资源`；`tests/` 和 `tools/` 在箭头外侧。
游戏代码不许引用 `tests/` 或 `tools/`。

## 3. 动手之前读什么

1. [GLOSSARY.md](GLOSSARY.md) —— 一个东西只有一个名字；`make terms` 会检查旧称。
2. [docs/tech/技术约定.md](docs/tech/技术约定.md) —— 广告牌、alpha cut、阴影剔除、桥面高度这些坑。
3. [tests/README.md](tests/README.md) —— **接缝表**：哪个能力归哪个套件、套件不覆盖什么。
4. [docs/tech/开发指南.md](docs/tech/开发指南.md) —— 加维度/主角/敌人/魔法书/UI/数值/测试的配方。
5. [review/README.md](review/README.md) —— 评审规范索引（按改动范围加载 `review/0X-*.md`）；[skills/README.md](skills/README.md) —— 自编技能（测试套件 / 数值调整 / 像素美术验收）。
6. 所在目录的 `AGENTS.md`（如 `scripts/core/AGENTS.md`、`tests/AGENTS.md`）——模块级约定。

## 4. 测试怎么写

- 位置：`tests/suites/<能力>_test.tscn` + 同名 `.gd`（runner 自动发现，不用登记）。
- 输出契约：每条断言一行 `TEST PASS  <说明>` / `TEST FAIL  <说明>`；
  结尾 `print("PROBE DONE fails=" + str(_fails))`，再 `get_tree().quit()`。
- **只打接缝**：调用方和测试走同一个接口（`Progression` / `HeroStats` / 关卡场景 / `SaveSystem`），
  不要去摸私有字段；期望值来自标准或手算，不要用被测代码自己算一遍。
- 截图：`Shot.shot(self, "user://xxx.png")`。**不要直接 `save_png`** ——
  无头模式拿不到图会抛错并中断当前函数，后面的断言全被跳过。
- 新增/删除断言后：`make baseline`。
- 别写仓库文件：测试的产物写 `user://`；要更新 `docs/` 里的图请跑 `make shots`（工具）。

## 5. 会咬人的坑（都真实发生过）

| 坑 | 正确做法 |
| --- | --- |
| headless 下 `get_image()` 为 null | 用 `Shot.shot()`；截图不是断言的一部分 |
| 广告牌被压扁 / 沉到地下 | `billboard = Enabled`、`alpha_cut = Discard`、`offset = (0, 高度/2)` |
| 阴影从上方看不见 | 阴影 QuadMesh 的 `cull_mode = Disabled` |
| 站在桥上脚被切掉 | **走人的平面 y ≤ 0.01**；河/桥画在地面着色器上，别摆 3D 薄板 |
| 怪刷进河里卡死 | 落点查地形（`is_walkable()`），并保留落水兜底捞回 |
| "全绿"但功能失效 | 数值 tick 要接进真实帧；基线防止套件悄悄少跑 |
| 测试结果依赖本机存档 | runner 会在每个套件前清 `user://` 存档/进度、跑完恢复；自己写测试别读旧档 |
| 文档里写绝对路径 / 旧命令 | 用 `make test-one`、`$GODOT`；`make check` 会抓失效链接 |
| 手改 `.import` / `.godot` / `assets/` 下第三方包 | 不动；要换资源按美术标准重新导入 |

## 6. 提交与推送

- 分支 `main`；提交信息中文、一句话说清"改了什么 + 为什么"（例：`刷怪不再落进河道：落点校验陆地 + 离主角 12m`）。
- 推送前 `make ci`；推送后 CI 在 `ci/tests.yml`（GitHub Actions，Godot 4.7.2 无头）。
- ⚠️ **推送 `.github/workflows/` 需要带 `workflow` scope 的 token**，当前工作常用 token 没有，
  所以 workflow 放在 `ci/tests.yml`；启用方法写在该文件头（搬过去即可）。

## 7. 常见任务 → 入口

| 我想…… | 去哪 |
| --- | --- |
| 加一个维度 / 一位主角 | [docs/tech/开发指南.md](docs/tech/开发指南.md)「加一个维度」 |
| 加敌人 / 魔法书 / UI 面板 | 同上对应小节 |
| 改键位 | `tests/suites/input_map_test.gd`（先红）→ `project.godot` → README/玩法教学 |
| 改存档字段 | `scripts/core/save_system.gd` + `save_system_test` |
| 改美术/UI 资源 | [docs/tech/skills/godot-pixel-asset-acceptance/](docs/tech/skills/godot-pixel-asset-acceptance/) |
| 查为什么这么设计 | [docs/tech/adr/](docs/tech/adr/)（ADR）、[docs/tech/技术约定.md](docs/tech/技术约定.md) |
| 看还没做什么 | [docs/design/路线图.md](docs/design/路线图.md) |
| 评审代码 / 写评审规范 | [review/README.md](review/README.md)（索引 + 按需加载） |
| 复现安全扫描（SAST/SCA/密钥/提示词注入） | `bash tools/security/run_security_scan.sh` → [docs/process/security/安全扫描报告-2026-12-27.md](docs/process/security/安全扫描报告-2026-12-27.md) |
| 刷新代码规模 / 覆盖估算 | `python3 tools/code_stats.py`、`python3 tools/test_coverage_estimate.py` |
| CodeBuddy / Cursor / Copilot 规则 | [.codebuddy/README.md](.codebuddy/README.md)、[.cursor/rules/project.mdc](.cursor/rules/project.mdc)、[.github/copilot-instructions.md](.github/copilot-instructions.md) |
