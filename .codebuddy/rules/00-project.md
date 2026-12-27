---
description: Mage Odyssey 项目总则（Godot 4.7.2 + GDScript 2.5D 割草 RPG）：命令、完成定义与红线
globs: "**/*"
alwaysApply: true
---
# Mage Odyssey 项目总则

- 项目：Godot 4.7.2 + GDScript 的 2.5D 俯视角割草 RPG（七个维度：森林/沙漠/海洋/污地/火山/冰川/圣殿）；完整手册见根目录 `AGENTS.md`。
- 入口命令（在仓库根执行）：
  - `make import` 首次导入资源；`make check` = 术语 + 文档引用 + 风格 + GDScript 编译 + CI pin；
  - `make test` 全量测试；`make test-one SUITE=<关键词>` 单套件；`make baseline` 更新 `tests/baseline.tsv`；
  - `make ci` = check + test；`make shots` 会重写 `docs/` 截图（慎用）。
- 完成定义：`make check` 与 `make test` 都绿；改行为补接缝断言；改断言条数跑 `make baseline`；文档同步（README / docs/README / GLOSSARY / 对应设计或美术标准）；不留临时脚本或截图。
- 红线：
  - 不 `git add -A`，只 stage 自己改的文件；提交信息中文、一句话、一个主题。
  - 游戏代码（`scripts/`、`scenes/`）不引用 `tests/` 或 `tools/`；测试不写仓库文件（用 `user://`）。
  - 不手改 `.godot/`、`.import`、`build/`；不删断言来"变绿"；不提交密钥。
  - 改键位三处同步：`project.godot` + `tests/suites/input_map_test.gd` + `README.md` / `docs/design/玩法教学.md`。
  - 2.5D 硬约定：广告牌 `billboard = ENABLED`、`alpha_cut = DISCARD`、`texture_filter = NEAREST`、`offset = (0, 高度/2)`；行走平面 `y ≤ 0.01`（见 `docs/tech/技术约定.md`）。
- 详细规范：`review/`（按需加载的评审规范）、`skills/`（自编技能）、`scripts/AGENTS.md` 等模块级 `AGENTS.md`、`tests/README.md`（接缝表）。
