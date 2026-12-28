# data/ · 纯文本数据约定

上级：[../AGENTS.md](../AGENTS.md)。评审清单：[../review/05-美术与场景资源.md](../review/05-美术与场景资源.md)。

## 内容
- `data/dialogue/`：对话/剧情文本（JSON 等纯文本），由 `DialogueSystem`（`scripts/core/dialogue_system.gd`）与 `dialogue_box.gd` 读取/展示。

## 约束
- 只放纯文本数据（JSON/CSV 等），**不放代码/脚本**（`scripts/` 才是逻辑）。
- 文本使用 UTF-8（无 BOM）、LF、文件末尾一个换行、行尾无空白（`make style` 检查 `.json/.txt`）。
- 不写死本地绝对路径；图片引用走 `res://` 或资源 id，不指向仓库外的文件。
- 改对话/剧情后跑相关套件（`make test-one SUITE=dialogue` 如存在；至少 `make check`），并确保引用的 id 在对话系统中有定义（不要孤儿条目）。
- 不把敏感信息/真实人名/联系方式写进数据文件；玩家可见文案遵循术语表（`GLOSSARY.md`）。
