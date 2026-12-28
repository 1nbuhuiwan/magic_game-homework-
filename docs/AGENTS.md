# docs/ · 文档约定

上级：[../AGENTS.md](../AGENTS.md)。评审清单：[../review/03-文档规范.md](../review/03-文档规范.md)。总导航：[README.md](README.md)。

## 目录分工
- `design/` 设计与需求文档：玩法教学、游戏说明、设计说明、关卡设计手册、精灵与骷髅人机制、魔法书设计、路线图；课程作业文档：`需求规格说明书`、`可行性研究报告`、`项目规划申报`（md + docx/pdf）、`reppit/`（调研/方案/计划/测试）。
- `art/` 美术标准（一个品类一文件夹/文件）：角色、怪物、UI、森林环境、海洋、圣殿、技能特效、AI 生图规范。
- `tech/` 工程：`技术约定.md`（2.5D 硬约定/踩坑）、`开发指南.md`（加东西的配方）、`调试模式.md`、`adr/`（架构决策记录）、`demo/`、`skills/`（早期课程实验版 skill）。
- `process/` 流程：`交接文档.md`、`打包说明.md`、`飞书同步说明.md`、`代码规模统计.md`、`测试覆盖报告.md`、`作业材料索引.md`、`security/`（安全扫描原始输出 + 报告）。
- `reviews/` 历史评审报告；`history/` 历史文档；`screenshots/` 截图。

## 硬约束
- **索引**：`docs/**/*.md` 每篇都要被 `docs/README.md` 列出（文件、文件名或任一上级文件夹被列出即可）；新的一级文档/目录要补 `docs/README.md` 与根 README 的文档索引。`tests/suites/*_test.tscn` 要在 `tests/README.md` 接缝表出现（`python3 tools/check_docs.py` 检查）。
- **链接**：用相对路径（相对当前 md 文件）；反引号里的 `res://` 路径必须存在；不写绝对路径（`/Users/...`）。`make check` 会抓失效链接。
- **术语**：以 `../GLOSSARY.md` 为准（维度/主角/技能/资源名称）；旧称只允许出现在 `> **旧版` 横幅段落或历史文档里（`make terms` 检查）。历史文档顶部加「历史文档」横幅，不改写历史正文。
- **风格**：UTF-8 无 BOM、LF、行尾无空白、文件末尾恰一个换行（`make style` / `.editorconfig`）。
- **与代码一致**：文档里的命令/路径/数字必须能对上仓库真实结构（例：CI 在 `ci/tests.yml`；测试套件数/断言数以 `tests/baseline.tsv` 和生成报告为准，不要手写过期数字）。生成报告由工具产出：`tools/code_stats.py`、`tools/test_coverage_estimate.py`、`tools/security/run_security_scan.sh`。
- 新增模块级 `AGENTS.md` 放在对应目录（已覆盖 `scripts/` 各主要子目录、`tests/`、`tools/`、`docs/`、`scenes/`、`assets/`、`resources/`、`data/`、`ci/`）；根 `AGENTS.md` 有目录地图与入口。
- 不要在 `docs/` 里放"会过时的当前状态"清单（放根 README）；不要提交临时截图/草稿。

## 改完必跑
```bash
make check        # terms + docs-check + style + lint-scripts + ci-pins
```
