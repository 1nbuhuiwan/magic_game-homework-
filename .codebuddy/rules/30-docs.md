---
description: 文档、索引、术语与链接规则
globs: "**/*.md, docs/**"
alwaysApply: false
---
# 文档规则

- 索引：`docs/**/*.md` 每篇都要被 `docs/README.md` 列出（文件、文件名或上级文件夹名出现即可）；新套件要进 `tests/README.md` 接缝表（`python3 tools/check_docs.py` 检查）。
- 链接：Markdown 用相对路径（相对当前文件）；反引号里的 `res://` 路径必须存在；禁止绝对路径 `/Users/...`。
- 术语：以 `GLOSSARY.md` 为准；旧称只允许出现在 `> **旧版` 横幅段落或历史文档里（`make terms` 检查）；历史文档顶部加「历史文档」横幅，不改写历史正文。
- 格式：UTF-8 无 BOM、LF、行尾无空白、文件末尾恰一个换行（`make style`，规则见 `.editorconfig`）。
- 事实一致：文档里的命令/路径/数字/目录必须与仓库真实结构一致（CI 在 `ci/tests.yml`，不是 `.github/workflows/`；测试套件数/断言数以 `tests/baseline.tsv` 与生成报告为准，不手写会过期的数字）。
- 生成物不要手改：`docs/process/代码规模统计.md`、`docs/process/测试覆盖报告.md`、`docs/process/security/raw/*` 由 `tools/` 下脚本/扫描工具产出。
- 改完跑 `make check`（terms + docs-check + style + lint-scripts + ci-pins）。
